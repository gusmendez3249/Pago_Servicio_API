package com.proyecto.servicios.service.autenticador;

import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;

import static org.junit.jupiter.api.Assertions.*;

/** Vectores del RFC 6238 (SHA-1) recortados a 6 dígitos, como los muestran las apps autenticadoras. */
class TotpTest {

    private static final String SECRETO_RFC = Totp.base32("12345678901234567890".getBytes(StandardCharsets.US_ASCII));

    @Test
    void base32_DelSecretoDelRfc() {
        assertEquals("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", SECRETO_RFC);
        assertArrayEquals("12345678901234567890".getBytes(StandardCharsets.US_ASCII), Totp.desdeBase32(SECRETO_RFC));
    }

    @Test
    void codigosDelRfc6238() {
        assertEquals("287082", Totp.codigo(SECRETO_RFC, Totp.pasoActual(59_000L)));
        assertEquals("081804", Totp.codigo(SECRETO_RFC, Totp.pasoActual(1_111_111_109_000L)));
        assertEquals("005924", Totp.codigo(SECRETO_RFC, Totp.pasoActual(1_234_567_890_000L)));
        assertEquals("279037", Totp.codigo(SECRETO_RFC, Totp.pasoActual(2_000_000_000_000L)));
    }

    @Test
    void aceptaUnIntervaloDeTolerancia_YNoUnCodigoYaUsado() {
        long ahora = 1_234_567_890_000L;
        long paso = Totp.pasoActual(ahora);
        String anterior = Totp.codigo(SECRETO_RFC, paso - 1);
        String actual = Totp.codigo(SECRETO_RFC, paso);

        assertEquals(paso - 1, Totp.verificar(SECRETO_RFC, anterior, null, ahora).orElseThrow());
        assertEquals(paso, Totp.verificar(SECRETO_RFC, actual, null, ahora).orElseThrow());
        assertTrue(Totp.verificar(SECRETO_RFC, actual, paso, ahora).isEmpty(), "el mismo código no sirve dos veces");
        assertTrue(Totp.verificar(SECRETO_RFC, Totp.codigo(SECRETO_RFC, paso - 2), null, ahora).isEmpty());
    }

    @Test
    void rechazaFormatosInvalidos() {
        long ahora = 59_000L;
        for (String codigo : new String[]{null, "", "28708", "2870822", "28708a", " 287082"}) {
            assertTrue(Totp.verificar(SECRETO_RFC, codigo, null, ahora).isEmpty(), String.valueOf(codigo));
        }
        assertTrue(Totp.verificar(null, "287082", null, ahora).isEmpty());
    }

    @Test
    void secretosNuevosSonDistintosYDe32Caracteres() {
        String a = Totp.generarSecreto();
        assertEquals(32, a.length());
        assertNotEquals(a, Totp.generarSecreto());
    }

    @Test
    void uriDeAlta() {
        assertEquals("otpauth://totp/BanGus:ana%20lopez?secret=ABC&issuer=BanGus&algorithm=SHA1&digits=6&period=30",
                Totp.uriAlta("BanGus", "ana lopez", "ABC"));
    }
}
