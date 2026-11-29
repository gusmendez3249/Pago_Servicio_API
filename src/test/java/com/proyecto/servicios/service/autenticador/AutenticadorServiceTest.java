package com.proyecto.servicios.service.autenticador;

import com.proyecto.servicios.config.onboarding.PasswordEncoderUtil;
import com.proyecto.servicios.dto.onboarding.DetalleErrorPago;
import com.proyecto.servicios.entity.onboarding.UsuarioLoginEntity;
import com.proyecto.servicios.enums.MotivoPago;
import com.proyecto.servicios.exception.AccesoDenegadoException;
import com.proyecto.servicios.exception.CuentaBloqueadaException;
import com.proyecto.servicios.repositorys.onboarding.UsuarioLoginRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.LocalDateTime;
import java.util.Base64;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** Autorización de pagos con contraseña + código de la app autenticadora. */
class AutenticadorServiceTest {

    private static final long AHORA = 1_800_000_000_000L;

    private final UsuarioLoginRepository repositorio = mock(UsuarioLoginRepository.class);
    private final PasswordEncoderUtil encoder = mock(PasswordEncoderUtil.class);
    private final CifradorTotp cifrador = new CifradorTotp(Base64.getEncoder().encodeToString(new byte[32]));
    private AutenticadorService servicio;
    private UsuarioLoginEntity usuario;
    private String secreto;

    @BeforeEach
    void setUp() {
        servicio = new AutenticadorService(repositorio, encoder, cifrador,
                new TransactionTemplate(mock(PlatformTransactionManager.class)));
        servicio.usarReloj(() -> AHORA);
        secreto = Totp.generarSecreto();
        usuario = UsuarioLoginEntity.builder().id(5L).username("ana").passwordHash("hash")
                .totpSecreto(cifrador.cifrar(secreto)).totpActivo(true).build();
        when(repositorio.findByIdParaActualizar(5L)).thenReturn(Optional.of(usuario));
        when(encoder.matches("Clave#2026x", "hash")).thenReturn(true);
    }

    private String codigo() {
        return Totp.codigo(secreto, Totp.pasoActual(AHORA));
    }

    @Test
    void contrasenaYCodigoCorrectos_Autorizan_YElCodigoNoSeReutiliza() {
        String codigo = codigo();
        assertDoesNotThrow(() -> servicio.autorizarPago(5L, "Clave#2026x", codigo));
        assertEquals(Totp.pasoActual(AHORA), usuario.getTotpUltimoPaso());

        AccesoDenegadoException repetido = assertThrows(AccesoDenegadoException.class,
                () -> servicio.autorizarPago(5L, "Clave#2026x", codigo));
        assertEquals(MotivoPago.AUTORIZACION_INCORRECTA, ((DetalleErrorPago) repetido.getDetalle()).getMotivo());
    }

    @Test
    void contrasenaIncorrecta_NoConsumeElCodigo_YCuentaElIntento() {
        AccesoDenegadoException ex = assertThrows(AccesoDenegadoException.class,
                () -> servicio.autorizarPago(5L, "mala", codigo()));
        assertEquals(4, ((DetalleErrorPago) ex.getDetalle()).getIntentosRestantes());
        assertNull(usuario.getTotpUltimoPaso());
    }

    @Test
    void cincoFallos_Bloquean15Minutos_YDespuesNiElCodigoCorrectoPasa() {
        for (int i = 0; i < 4; i++) {
            assertThrows(AccesoDenegadoException.class, () -> servicio.autorizarPago(5L, "Clave#2026x", "000000"));
        }
        CuentaBloqueadaException bloqueo = assertThrows(CuentaBloqueadaException.class,
                () -> servicio.autorizarPago(5L, "Clave#2026x", "000000"));
        assertEquals(MotivoPago.AUTORIZACION_BLOQUEADA, ((DetalleErrorPago) bloqueo.getDetalle()).getMotivo());
        assertTrue(usuario.getAutorizacionBloqueadaHasta().isAfter(LocalDateTime.now().plusMinutes(14)));
        assertThrows(CuentaBloqueadaException.class, () -> servicio.autorizarPago(5L, "Clave#2026x", codigo()));
    }

    @Test
    void sinAppAutenticadora_SeRechazaConSuMotivo() {
        usuario.setTotpActivo(false);
        AccesoDenegadoException ex = assertThrows(AccesoDenegadoException.class,
                () -> servicio.autorizarPago(5L, "Clave#2026x", codigo()));
        assertEquals(MotivoPago.SIN_AUTENTICADOR, ((DetalleErrorPago) ex.getDetalle()).getMotivo());
    }

    @Test
    void prepararSegundoFactor_SoloDaDeAltaSiNoHayAppActiva() {
        assertEquals("AUTENTICADOR", servicio.prepararSegundoFactor(usuario).build().getTipo());

        UsuarioLoginEntity nuevo = UsuarioLoginEntity.builder().username("beto").build();
        var alta = servicio.prepararSegundoFactor(nuevo).build();
        assertEquals("ALTA_AUTENTICADOR", alta.getTipo());
        assertEquals(alta.getSecreto(), cifrador.descifrar(nuevo.getTotpSecreto()));
        assertFalse(nuevo.getTotpActivo());
    }
}
