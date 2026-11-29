package com.proyecto.servicios.service.autenticador;

import com.proyecto.servicios.config.onboarding.PasswordEncoderUtil;
import com.proyecto.servicios.dto.onboarding.DetalleErrorPago;
import com.proyecto.servicios.dto.onboarding.SegundoFactorResponse;
import com.proyecto.servicios.entity.onboarding.UsuarioLoginEntity;
import com.proyecto.servicios.enums.MotivoPago;
import com.proyecto.servicios.exception.AccesoDenegadoException;
import com.proyecto.servicios.exception.CuentaBloqueadaException;
import com.proyecto.servicios.repositorys.onboarding.UsuarioLoginRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDateTime;
import java.util.OptionalLong;
import java.util.function.LongSupplier;

/**
 * Segundo factor con app autenticadora (TOTP). Reemplaza al PIN:
 * <ul>
 *   <li>Inicio de sesión: contraseña y luego el código de 6 dígitos (ver AuthService).</li>
 *   <li>Pagos: contraseña + código en la misma solicitud ({@link #autorizarPago}).</li>
 *   <li>Un código solo sirve una vez: se guarda el último intervalo aceptado.</li>
 * </ul>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class AutenticadorService {

    public static final String EMISOR = "BanGus";
    public static final int MAX_INTENTOS_PAGO = 5;
    public static final int MINUTOS_BLOQUEO_PAGO = 15;

    private final UsuarioLoginRepository usuarioLoginRepository;
    private final PasswordEncoderUtil passwordEncoder;
    private final CifradorTotp cifrador;
    private final TransactionTemplate transactionTemplate;

    /** Reloj inyectable para pruebas. */
    private LongSupplier reloj = System::currentTimeMillis;

    void usarReloj(LongSupplier reloj) {
        this.reloj = reloj;
    }

    /**
     * Si el usuario aún no tiene app autenticadora, le asigna un secreto nuevo (cifrado; el llamador guarda la
     * entidad) y devuelve los datos del alta. Cada intento de login sin confirmar genera un secreto distinto.
     */
    public SegundoFactorResponse.SegundoFactorResponseBuilder prepararSegundoFactor(UsuarioLoginEntity usuario) {
        if (Boolean.TRUE.equals(usuario.getTotpActivo()) && usuario.getTotpSecreto() != null) {
            return SegundoFactorResponse.builder().tipo("AUTENTICADOR");
        }
        String secreto = Totp.generarSecreto();
        usuario.setTotpSecreto(cifrador.cifrar(secreto));
        usuario.setTotpActivo(false);
        usuario.setTotpUltimoPaso(null);
        String uri = Totp.uriAlta(EMISOR, usuario.getUsername(), secreto);
        return SegundoFactorResponse.builder()
                .tipo("ALTA_AUTENTICADOR")
                .secreto(secreto)
                .uriAlta(uri)
                .qr(CodigoQr.pngDataUri(uri));
    }

    /**
     * Verifica el código contra el secreto del usuario. Si es válido registra el intervalo usado y confirma el alta
     * (no persiste: el llamador guarda la entidad dentro de su transacción).
     */
    public boolean verificarYConsumir(UsuarioLoginEntity usuario, String codigo) {
        if (usuario.getTotpSecreto() == null) {
            return false;
        }
        String secreto = cifrador.descifrar(usuario.getTotpSecreto());
        OptionalLong paso = Totp.verificar(secreto, codigo, usuario.getTotpUltimoPaso(), reloj.getAsLong());
        if (paso.isEmpty()) {
            return false;
        }
        usuario.setTotpUltimoPaso(paso.getAsLong());
        usuario.setTotpActivo(true);
        return true;
    }

    private enum Resultado { AUTORIZADO, INCORRECTO, BLOQUEADO, SIN_AUTENTICADOR }

    private record Evaluacion(Resultado resultado, Integer intentosRestantes) {
    }

    /**
     * Autoriza un pago con la contraseña y el código de la app autenticadora. Tras {@value #MAX_INTENTOS_PAGO}
     * intentos fallidos bloquea las autorizaciones {@value #MINUTOS_BLOQUEO_PAGO} minutos.
     *
     * @throws AccesoDenegadoException  403 AUTORIZACION_INCORRECTA o SIN_AUTENTICADOR
     * @throws CuentaBloqueadaException 423 AUTORIZACION_BLOQUEADA
     */
    public void autorizarPago(Long usuarioId, String password, String codigo) {
        // La transacción devuelve el resultado y se lanza fuera de ella: así el contador de intentos sí se guarda
        Evaluacion evaluacion = transactionTemplate.execute(status -> evaluarPago(usuarioId, password, codigo));
        if (evaluacion == null) {
            evaluacion = new Evaluacion(Resultado.INCORRECTO, null);
        }
        switch (evaluacion.resultado()) {
            case AUTORIZADO -> {
                // continúa el pago
            }
            case BLOQUEADO -> throw new CuentaBloqueadaException(
                    "Las autorizaciones de pago están bloqueadas por exceso de intentos fallidos. Intente de nuevo en "
                            + MINUTOS_BLOQUEO_PAGO + " minutos.",
                    DetalleErrorPago.builder().motivo(MotivoPago.AUTORIZACION_BLOQUEADA)
                            .minutosBloqueo(MINUTOS_BLOQUEO_PAGO).build());
            case SIN_AUTENTICADOR -> throw new AccesoDenegadoException(
                    "El usuario no tiene una app autenticadora dada de alta.", MotivoPago.SIN_AUTENTICADOR);
            default -> throw new AccesoDenegadoException("La contraseña o el código del autenticador no son válidos.",
                    DetalleErrorPago.builder().motivo(MotivoPago.AUTORIZACION_INCORRECTA)
                            .intentosRestantes(evaluacion.intentosRestantes()).build());
        }
    }

    private Evaluacion evaluarPago(Long usuarioId, String password, String codigo) {
        UsuarioLoginEntity usuario = usuarioLoginRepository.findByIdParaActualizar(usuarioId).orElse(null);
        if (usuario == null) {
            passwordEncoder.simularVerificacion(password);
            return new Evaluacion(Resultado.INCORRECTO, null);
        }
        LocalDateTime ahora = LocalDateTime.now();
        if (usuario.getAutorizacionBloqueadaHasta() != null && usuario.getAutorizacionBloqueadaHasta().isAfter(ahora)) {
            return new Evaluacion(Resultado.BLOQUEADO, null);
        }
        if (!Boolean.TRUE.equals(usuario.getTotpActivo())) {
            passwordEncoder.simularVerificacion(password);
            return new Evaluacion(Resultado.SIN_AUTENTICADOR, null);
        }

        // Se evalúan ambos factores siempre: la respuesta no revela cuál de los dos falló
        boolean passwordValida = password != null && passwordEncoder.matches(password, usuario.getPasswordHash());
        boolean codigoValido = passwordValida && verificarYConsumir(usuario, codigo);
        if (passwordValida && codigoValido) {
            usuario.setAutorizacionIntentos(0);
            usuario.setAutorizacionBloqueadaHasta(null);
            usuarioLoginRepository.save(usuario);
            return new Evaluacion(Resultado.AUTORIZADO, null);
        }

        int intentos = (usuario.getAutorizacionIntentos() == null ? 0 : usuario.getAutorizacionIntentos()) + 1;
        if (intentos >= MAX_INTENTOS_PAGO) {
            usuario.setAutorizacionIntentos(0);
            usuario.setAutorizacionBloqueadaHasta(ahora.plusMinutes(MINUTOS_BLOQUEO_PAGO));
            usuarioLoginRepository.save(usuario);
            log.warn("Autorizaciones de pago bloqueadas por intentos fallidos. usuarioId={}", usuarioId);
            return new Evaluacion(Resultado.BLOQUEADO, null);
        }
        usuario.setAutorizacionIntentos(intentos);
        usuarioLoginRepository.save(usuario);
        return new Evaluacion(Resultado.INCORRECTO, MAX_INTENTOS_PAGO - intentos);
    }
}
