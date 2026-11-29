package com.proyecto.servicios.service.onboarding;

import com.proyecto.servicios.config.onboarding.PasswordEncoderUtil;
import com.proyecto.servicios.dto.onboarding.LoginRequest;
import com.proyecto.servicios.config.onboarding.TokenUtil;
import com.proyecto.servicios.dto.onboarding.LoginResponse;
import com.proyecto.servicios.dto.onboarding.VerificacionLoginRequest;
import com.proyecto.servicios.enums.MotivoPago;
import com.proyecto.servicios.dto.onboarding.DetalleErrorPago;
import com.proyecto.servicios.exception.SegundoFactorException;
import com.proyecto.servicios.service.autenticador.AutenticadorService;
import com.proyecto.servicios.service.autenticador.CifradorTotp;
import com.proyecto.servicios.service.autenticador.Totp;
import com.proyecto.servicios.entity.onboarding.ClienteEntity;
import com.proyecto.servicios.entity.onboarding.UsuarioLoginEntity;
import com.proyecto.servicios.exception.CuentaBloqueadaException;
import com.proyecto.servicios.exception.NoAutenticadoException;
import com.proyecto.servicios.repositorys.onboarding.UsuarioLoginRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.Spy;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDateTime;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    static final String CLAVE = java.util.Base64.getEncoder().encodeToString(new byte[32]);

    @Mock
    private UsuarioLoginRepository usuarioLoginRepository;

    @Mock
    private PasswordEncoderUtil passwordEncoderUtil;

    // TransactionTemplate real sobre un gestor de transacciones simulado: ejecuta el callback tal cual
    @Spy
    private TransactionTemplate transactionTemplate = new TransactionTemplate(mock(PlatformTransactionManager.class));

    private AuthService authService;
    private UsuarioLoginEntity usuarioMock;

    @BeforeEach
    void setUp() {
        AutenticadorService autenticador = new AutenticadorService(usuarioLoginRepository, passwordEncoderUtil,
                new CifradorTotp(CLAVE), transactionTemplate);
        authService = new AuthService(usuarioLoginRepository, passwordEncoderUtil, transactionTemplate,
                mock(SesionService.class), autenticador);

        ClienteEntity clienteMock = ClienteEntity.builder()
                .id(1L)
                .nombre("Juan")
                .apellidoPaterno("Pérez")
                .activo(true)
                .build();

        usuarioMock = UsuarioLoginEntity.builder()
                .id(1L)
                .username("juan_perez")
                .passwordHash("encoded_hash")
                .isLoggedIn(false)
                .cliente(clienteMock)
                .build();
    }

    private LoginResponse primerPaso() {
        when(usuarioLoginRepository.findByUsername("juan_perez")).thenReturn(Optional.of(usuarioMock));
        when(passwordEncoderUtil.matches("Password123!", "encoded_hash")).thenReturn(true);
        return authService.login(LoginRequest.builder().bandera(1).username("juan_perez").password("Password123!").build());
    }

    private String codigoActual(String secreto) {
        return Totp.codigo(secreto, Totp.pasoActual(System.currentTimeMillis()));
    }

    private LoginResponse segundoPaso(String desafio, String codigo) {
        when(usuarioLoginRepository.findByDesafioHashParaActualizar(TokenUtil.hash(desafio))).thenReturn(Optional.of(usuarioMock));
        return authService.verificar(new VerificacionLoginRequest(desafio, codigo));
    }

    @Test
    void login_ContrasenaCorrecta_SinAutenticador_PideAltaConQrYNoEntregaSesion() {
        LoginResponse r = primerPaso();

        assertFalse(r.getIsLoggedIn());
        assertNull(r.getToken());
        assertEquals("ALTA_AUTENTICADOR", r.getSegundoFactor().getTipo());
        assertTrue(r.getSegundoFactor().getQr().startsWith("data:image/png;base64,"));
        assertTrue(r.getSegundoFactor().getUriAlta().startsWith("otpauth://totp/BanGus:juan_perez?secret="));
        assertEquals(300, r.getSegundoFactor().getExpiraEnSegundos());
        // En la base: el secreto cifrado y solo el hash del desafío
        assertNotEquals(r.getSegundoFactor().getSecreto(), usuarioMock.getTotpSecreto());
        assertTrue(usuarioMock.getTotpSecreto().startsWith("v1:"));
        assertEquals(TokenUtil.hash(r.getSegundoFactor().getDesafio()), usuarioMock.getDesafioHash());
        assertFalse(usuarioMock.getTotpActivo());
    }

    @Test
    void verificar_CodigoCorrecto_ConfirmaElAltaYEmiteTokenGuardandoSoloSuHash() {
        LoginResponse r = primerPaso();
        String secreto = r.getSegundoFactor().getSecreto();

        LoginResponse sesion = segundoPaso(r.getSegundoFactor().getDesafio(), codigoActual(secreto));

        assertTrue(sesion.getIsLoggedIn());
        assertEquals(43, sesion.getToken().length());
        assertEquals("Bearer", sesion.getTipoToken());
        assertEquals("CLIENTE", sesion.getRol());
        assertEquals(TokenUtil.hash(sesion.getToken()), usuarioMock.getTokenHash());
        assertTrue(usuarioMock.getTotpActivo());
        assertNull(usuarioMock.getDesafioHash(), "el desafío es de un solo uso");
    }

    @Test
    void login_ConAutenticadorActivo_SoloPideElCodigoYNoCambiaElSecreto() {
        LoginResponse alta = primerPaso();
        segundoPaso(alta.getSegundoFactor().getDesafio(), codigoActual(alta.getSegundoFactor().getSecreto()));
        String secretoGuardado = usuarioMock.getTotpSecreto();

        LoginResponse r = primerPaso();

        assertEquals("AUTENTICADOR", r.getSegundoFactor().getTipo());
        assertNull(r.getSegundoFactor().getQr());
        assertNull(r.getSegundoFactor().getSecreto());
        assertEquals(secretoGuardado, usuarioMock.getTotpSecreto());
    }

    @Test
    void verificar_ElMismoCodigoNoSirveDosVeces() {
        LoginResponse alta = primerPaso();
        String secreto = alta.getSegundoFactor().getSecreto();
        String codigo = codigoActual(secreto);
        segundoPaso(alta.getSegundoFactor().getDesafio(), codigo);

        LoginResponse otra = primerPaso();
        SegundoFactorException ex = assertThrows(SegundoFactorException.class,
                () -> segundoPaso(otra.getSegundoFactor().getDesafio(), codigo));
        assertEquals(401, ex.getCodigo());
    }

    @Test
    void verificar_CincoCodigosIncorrectos_DescartanElDesafio() {
        LoginResponse r = primerPaso();
        String desafio = r.getSegundoFactor().getDesafio();
        for (int i = 4; i >= 1; i--) {
            SegundoFactorException ex = assertThrows(SegundoFactorException.class, () -> segundoPaso(desafio, "000000"));
            assertEquals(MotivoPago.CODIGO_INCORRECTO, ((DetalleErrorPago) ex.getDetalle()).getMotivo());
            assertEquals(i, ((DetalleErrorPago) ex.getDetalle()).getIntentosRestantes());
        }
        SegundoFactorException ultimo = assertThrows(SegundoFactorException.class, () -> segundoPaso(desafio, "000000"));
        assertEquals(MotivoPago.DESAFIO_VENCIDO, ((DetalleErrorPago) ultimo.getDetalle()).getMotivo());
        assertNull(usuarioMock.getDesafioHash());
    }

    @Test
    void verificar_DesafioVencidoOInexistente() {
        LoginResponse r = primerPaso();
        usuarioMock.setDesafioExpira(LocalDateTime.now().minusSeconds(1));
        SegundoFactorException vencido = assertThrows(SegundoFactorException.class,
                () -> segundoPaso(r.getSegundoFactor().getDesafio(), codigoActual(r.getSegundoFactor().getSecreto())));
        assertEquals(MotivoPago.DESAFIO_VENCIDO, ((DetalleErrorPago) vencido.getDetalle()).getMotivo());

        when(usuarioLoginRepository.findByDesafioHashParaActualizar(any())).thenReturn(Optional.empty());
        assertThrows(SegundoFactorException.class,
                () -> authService.verificar(new VerificacionLoginRequest("x".repeat(43), "123456")));
    }

    @Test
    void login_UsuarioInexistente_LanzaExcepcion() {
        LoginRequest request = LoginRequest.builder()
                .bandera(1)
                .username("inexistente")
                .password("1234")
                .build();

        when(usuarioLoginRepository.findByUsername("inexistente")).thenReturn(Optional.empty());

        NoAutenticadoException ex = assertThrows(NoAutenticadoException.class, () -> authService.login(request));
        // Mismo código y mensaje que una contraseña incorrecta: no revela si el usuario existe
        assertEquals(401, ex.getCodigo());
        assertEquals("Credenciales inválidas.", ex.getMessage());
    }

    @Test
    void login_ContrasenaIncorrecta_RegistraIntentoFallido() {
        LoginRequest request = LoginRequest.builder()
                .bandera(1).username("juan_perez").password("mala").build();
        when(usuarioLoginRepository.findByUsername("juan_perez")).thenReturn(Optional.of(usuarioMock));
        when(passwordEncoderUtil.matches("mala", "encoded_hash")).thenReturn(false);

        NoAutenticadoException ex = assertThrows(NoAutenticadoException.class, () -> authService.login(request));

        assertEquals(401, ex.getCodigo());
        assertEquals("Credenciales inválidas.", ex.getMessage());
        verify(usuarioLoginRepository).registrarIntentoFallido(eq(1L), eq(AuthService.MAX_INTENTOS_FALLIDOS), any());
    }

    @Test
    void login_CuentaBloqueada_Lanza423SinVerificarCredencial() {
        usuarioMock.setBloqueadoHasta(LocalDateTime.now().plusMinutes(10));
        LoginRequest request = LoginRequest.builder()
                .bandera(1).username("juan_perez").password("Password123!").build();
        when(usuarioLoginRepository.findByUsername("juan_perez")).thenReturn(Optional.of(usuarioMock));

        CuentaBloqueadaException ex = assertThrows(CuentaBloqueadaException.class, () -> authService.login(request));

        assertEquals(423, ex.getCodigo());
        verify(passwordEncoderUtil, never()).matches(any(), any());
    }

    @Test
    void login_ClienteInactivo_ConCredencialIncorrecta_NoRevelaEstado() {
        usuarioMock.getCliente().setActivo(false);
        LoginRequest request = LoginRequest.builder()
                .bandera(1).username("juan_perez").password("mala").build();
        when(usuarioLoginRepository.findByUsername("juan_perez")).thenReturn(Optional.of(usuarioMock));

        NoAutenticadoException ex = assertThrows(NoAutenticadoException.class, () -> authService.login(request));

        assertEquals(401, ex.getCodigo());
    }
}
