package com.proyecto.servicios.service.onboarding;

import com.proyecto.servicios.config.onboarding.PasswordEncoderUtil;
import com.proyecto.servicios.config.onboarding.TokenUtil;
import com.proyecto.servicios.dto.onboarding.LoginRequest;
import com.proyecto.servicios.dto.onboarding.DetalleErrorPago;
import com.proyecto.servicios.dto.onboarding.LoginResponse;
import com.proyecto.servicios.dto.onboarding.SegundoFactorResponse;
import com.proyecto.servicios.dto.onboarding.VerificacionLoginRequest;
import com.proyecto.servicios.enums.MotivoPago;
import com.proyecto.servicios.exception.SegundoFactorException;
import com.proyecto.servicios.service.autenticador.AutenticadorService;
import com.proyecto.servicios.entity.onboarding.ClienteEntity;
import com.proyecto.servicios.entity.onboarding.UsuarioLoginEntity;
import com.proyecto.servicios.exception.ClienteInactivoException;
import com.proyecto.servicios.exception.CuentaBloqueadaException;
import com.proyecto.servicios.exception.NoAutenticadoException;
import com.proyecto.servicios.repositorys.onboarding.UsuarioLoginRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.hibernate.Hibernate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import org.springframework.scheduling.annotation.Scheduled;

import java.time.Duration;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.List;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthService {

    private final UsuarioLoginRepository usuarioLoginRepository;
    private final PasswordEncoderUtil passwordEncoderUtil;
    private final TransactionTemplate transactionTemplate;
    private final SesionService sesionService;
    private final AutenticadorService autenticadorService;

    /** Bloqueo por usuario + IP. Sin Spring (pruebas) se usa uno en memoria. */
    @org.springframework.beans.factory.annotation.Autowired(required = false)
    private ProteccionLogin proteccionLogin = new ProteccionLogin(
            com.proyecto.servicios.config.LimitadorTasa.enMemoria(System::currentTimeMillis), "");

    private static final int INACTIVIDAD_MINUTOS_MAX = 5;
    /**
     * Bloqueo GLOBAL de la cuenta (desde cualquier IP): umbral alto, solo para la fuerza bruta distribuida. El bloqueo
     * habitual es por usuario + IP ({@link ProteccionLogin}): un tercero ya no puede bloquear la cuenta de otra persona.
     */
    static final short MAX_INTENTOS_FALLIDOS = 20;
    private static final int BLOQUEO_MINUTOS = 15;
    // Mismo mensaje para usuario inexistente y credencial incorrecta: no revela qué usuarios existen
    private static final String CREDENCIALES_INVALIDAS = "Credenciales inválidas.";
    /** Vigencia del desafío del segundo paso y sus intentos. */
    static final int DESAFIO_SEGUNDOS = 300;
    static final int MAX_INTENTOS_CODIGO = 5;

    /**
     * Primer paso: usuario y contraseña. Si son válidos NO se entrega todavía la sesión: se devuelve un desafío y hay
     * que enviar el código de la app autenticadora a {@link #verificar}. Si el usuario no tiene app, la respuesta
     * trae el QR para darla de alta.
     */
    public LoginResponse login(LoginRequest request) {
        LocalDateTime ahora = LocalDateTime.now();
        String username = request.getUsername().trim();
        proteccionLogin.verificar(username);

        // Fase 1 (transacción corta): leer usuario, verificar bloqueo y expirar sesión inactiva
        UsuarioLoginEntity usuario = transactionTemplate.execute(status -> cargarUsuario(username, ahora));
        if (usuario == null) {
            // Usuario inexistente: se ejecuta igualmente una verificación PBKDF2 contra un hash ficticio para que
            // el tiempo de respuesta sea el mismo que con una contraseña incorrecta y no revele qué usuarios existen
            proteccionLogin.registrarFallo(username);
            passwordEncoderUtil.simularVerificacion(request.getPassword());
            throw new NoAutenticadoException(CREDENCIALES_INVALIDAS);
        }

        // Fase 2 (sin transacción): la verificación PBKDF2 es costosa a propósito y no debe retener
        // una conexión del pool mientras se calcula
        if (!passwordEncoderUtil.matches(request.getPassword(), usuario.getPasswordHash())) {
            proteccionLogin.registrarFallo(username);
            transactionTemplate.executeWithoutResult(status -> usuarioLoginRepository.registrarIntentoFallido(
                    usuario.getId(), MAX_INTENTOS_FALLIDOS, ahora.plusMinutes(BLOQUEO_MINUTOS)));
            throw new NoAutenticadoException(CREDENCIALES_INVALIDAS);
        }

        // Solo tras validar la credencial se informa que el cliente está inactivo (evita revelar el estado a terceros)
        ClienteEntity cliente = usuario.getCliente();
        if (cliente != null && Boolean.FALSE.equals(cliente.getActivo())) {
            throw new ClienteInactivoException("El cliente asociado a este usuario se encuentra inactivo.");
        }

        // Migra hashes del esquema antiguo (SHA-256 con sal fija) a PBKDF2 (también fuera de la transacción)
        if (passwordEncoderUtil.requiereRecifrado(usuario.getPasswordHash())) {
            usuario.setPasswordHash(passwordEncoderUtil.encode(request.getPassword()));
        }

        // Fase 3 (transacción corta): desafío del segundo paso (en base de datos solo su hash)
        String desafio = TokenUtil.generar();
        SegundoFactorResponse segundoFactor = autenticadorService.prepararSegundoFactor(usuario)
                .desafio(desafio)
                .expiraEnSegundos(DESAFIO_SEGUNDOS)
                .build();
        usuario.setDesafioHash(TokenUtil.hash(desafio));
        usuario.setDesafioExpira(LocalDateTime.now().plusSeconds(DESAFIO_SEGUNDOS));
        usuario.setDesafioIntentos(0);
        transactionTemplate.executeWithoutResult(status -> usuarioLoginRepository.save(usuario));

        return LoginResponse.builder()
                .username(usuario.getUsername())
                .isLoggedIn(false)
                .rol(usuario.getRol())
                .segundoFactor(segundoFactor)
                .mensaje("ALTA_AUTENTICADOR".equals(segundoFactor.getTipo())
                        ? "Contraseña correcta. Da de alta tu app autenticadora y escribe el código."
                        : "Contraseña correcta. Escribe el código de tu app autenticadora.")
                .build();
    }

    /**
     * Segundo paso: desafío + código de 6 dígitos. Con el código válido se emite el token de sesión. Tras
     * {@value #MAX_INTENTOS_CODIGO} códigos incorrectos el desafío se descarta y hay que volver a escribir la contraseña.
     *
     * @throws SegundoFactorException 401 CODIGO_INCORRECTO o DESAFIO_VENCIDO
     */
    public LoginResponse verificar(VerificacionLoginRequest request) {
        String desafioHash = TokenUtil.hash(request.getDesafio());
        ResultadoVerificacion resultado = transactionTemplate.execute(status -> verificarEnTransaccion(desafioHash, request.getCodigo()));
        if (resultado == null || resultado.vencido()) {
            throw new SegundoFactorException("El código venció o se agotaron los intentos. Inicia sesión de nuevo.",
                    DetalleErrorPago.de(MotivoPago.DESAFIO_VENCIDO));
        }
        if (resultado.token() == null) {
            proteccionLogin.registrarFallo(resultado.usuario().getUsername());
            throw new SegundoFactorException("El código de la app autenticadora no es válido.",
                    DetalleErrorPago.builder().motivo(MotivoPago.CODIGO_INCORRECTO)
                            .intentosRestantes(resultado.intentosRestantes()).build());
        }

        UsuarioLoginEntity usuario = resultado.usuario();
        proteccionLogin.limpiar(usuario.getUsername());
        ClienteEntity cliente = usuario.getCliente();
        String nombreCliente = cliente != null ? cliente.getNombre() + " " + cliente.getApellidoPaterno() : usuario.getUsername();
        return LoginResponse.builder()
                .username(usuario.getUsername())
                .nombreCliente(nombreCliente)
                .isLoggedIn(true)
                .ultimaActividad(usuario.getUltimaActividad())
                .token(resultado.token())
                .tipoToken("Bearer")
                .expiraEnMinutos(SesionService.INACTIVIDAD_MINUTOS)
                .rol(usuario.getRol())
                .mensaje("Inicio de sesión exitoso")
                .build();
    }

    private record ResultadoVerificacion(UsuarioLoginEntity usuario, String token, boolean vencido, Integer intentosRestantes) {
    }

    private ResultadoVerificacion verificarEnTransaccion(String desafioHash, String codigo) {
        UsuarioLoginEntity usuario = usuarioLoginRepository.findByDesafioHashParaActualizar(desafioHash).orElse(null);
        if (usuario == null) {
            return null;
        }
        if (usuario.getDesafioExpira() == null || usuario.getDesafioExpira().isBefore(LocalDateTime.now())) {
            usuario.descartarDesafio();
            usuarioLoginRepository.save(usuario);
            return new ResultadoVerificacion(usuario, null, true, null);
        }
        if (!autenticadorService.verificarYConsumir(usuario, codigo)) {
            int intentos = usuario.getDesafioIntentos() + 1;
            if (intentos >= MAX_INTENTOS_CODIGO) {
                usuario.descartarDesafio();
                usuarioLoginRepository.save(usuario);
                return new ResultadoVerificacion(usuario, null, true, null);
            }
            usuario.setDesafioIntentos(intentos);
            usuarioLoginRepository.save(usuario);
            return new ResultadoVerificacion(usuario, null, false, MAX_INTENTOS_CODIGO - intentos);
        }

        // Código válido: is_logged_in = true, reiniciar intentos y emitir el token (en base de datos solo su hash)
        String token = TokenUtil.generar();
        usuario.descartarDesafio();
        usuario.setIntentosFallidos((short) 0);
        usuario.setBloqueadoHasta(null);
        usuario.setIsLoggedIn(true);
        usuario.setUltimaActividad(LocalDateTime.now());
        usuario.setTokenHash(TokenUtil.hash(token));
        usuario.setTokenExpira(LocalDateTime.now().plusMinutes(SesionService.INACTIVIDAD_MINUTOS));
        usuarioLoginRepository.save(usuario);
        Hibernate.initialize(usuario.getCliente());
        return new ResultadoVerificacion(usuario, token, false, null);
    }

    /**
     * Cierra la sesión del dueño del token: queda sin sesión ni token, por lo que deja de servir de inmediato.
     *
     * @throws NoAutenticadoException 401 si el token falta, es inválido o ya venció
     */
    public void logout(String authorization) {
        SesionUsuario sesion = sesionService.autenticar(authorization);
        transactionTemplate.executeWithoutResult(status -> usuarioLoginRepository.findById(sesion.usuarioId()).ifPresent(usuario -> {
            usuario.cerrarSesion();
            usuarioLoginRepository.save(usuario);
        }));
        log.info("Sesión cerrada por logout para usuario: {}", sesion.username());
    }

    /** Devuelve el usuario (o null si no existe) con su cliente ya cargado para usarlo fuera de la transacción. */
    private UsuarioLoginEntity cargarUsuario(String username, LocalDateTime ahora) {
        UsuarioLoginEntity usuario = usuarioLoginRepository.findByUsername(username).orElse(null);
        if (usuario == null) {
            return null;
        }

        if (usuario.getBloqueadoHasta() != null && usuario.getBloqueadoHasta().isAfter(ahora)) {
            long minutos = Math.max(1, minutosEntre(ahora, usuario.getBloqueadoHasta()));
            throw new CuentaBloqueadaException("Cuenta bloqueada temporalmente por exceso de intentos fallidos. Intente de nuevo en " + minutos + " minuto(s).");
        }

        // Verificar inactividad previa de 5 minutos si ya estaba logueado
        if (Boolean.TRUE.equals(usuario.getIsLoggedIn()) && usuario.getUltimaActividad() != null) {
            long minutosInactivo = minutosEntre(usuario.getUltimaActividad(), ahora);
            if (minutosInactivo >= INACTIVIDAD_MINUTOS_MAX) {
                usuario.cerrarSesion();
                usuarioLoginRepository.save(usuario);
                log.info("Sesión expirada automáticamente para usuario {} por inactividad de {} min", username, minutosInactivo);
            }
        }

        // La relación con el cliente es LAZY: se inicializa mientras la sesión de Hibernate sigue abierta
        Hibernate.initialize(usuario.getCliente());
        return usuario;
    }

    @Transactional
    @Scheduled(fixedRate = 60000)
    public void cerrarSesionesInactivasAutomaticamente() {
        List<UsuarioLoginEntity> usuariosActivos = usuarioLoginRepository.findByIsLoggedInTrue();
        LocalDateTime ahora = LocalDateTime.now();
        for (UsuarioLoginEntity u : usuariosActivos) {
            if (u.getUltimaActividad() != null) {
                long minutos = minutosEntre(u.getUltimaActividad(), ahora);
                if (minutos >= INACTIVIDAD_MINUTOS_MAX) {
                    u.cerrarSesion();
                    usuarioLoginRepository.save(u);
                    log.info("Sesión inactiva cerrada automáticamente en segundo plano para usuario: {} (Inactivo {} min)", u.getUsername(), minutos);
                }
            }
        }
    }

    /**
     * Minutos entre dos fechas locales. Se convierten a la zona del servidor antes de restar para que
     * un cambio de horario (DST) no altere el cálculo de bloqueo e inactividad.
     */
    private static long minutosEntre(LocalDateTime desde, LocalDateTime hasta) {
        ZoneId zona = ZoneId.systemDefault();
        return Duration.between(desde.atZone(zona), hasta.atZone(zona)).toMinutes();
    }
}
