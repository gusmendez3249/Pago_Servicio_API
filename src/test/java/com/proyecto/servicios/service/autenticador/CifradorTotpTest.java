package com.proyecto.servicios.service.autenticador;

import org.junit.jupiter.api.Test;

import java.util.Base64;

import static org.junit.jupiter.api.Assertions.*;

class CifradorTotpTest {

    private static final String CLAVE = Base64.getEncoder().encodeToString(new byte[32]);

    @Test
    void cifraConIvAleatorioYDescifra() {
        CifradorTotp cifrador = new CifradorTotp(CLAVE);
        String a = cifrador.cifrar("GEZDGNBVGY3TQOJQ");
        String b = cifrador.cifrar("GEZDGNBVGY3TQOJQ");
        assertNotEquals(a, b);
        assertFalse(a.contains("GEZDGNBVGY3TQOJQ"));
        assertEquals("GEZDGNBVGY3TQOJQ", cifrador.descifrar(a));
    }

    @Test
    void otraClaveNoDescifra_YUnTextoAlteradoSeDetecta() {
        String cifrado = new CifradorTotp(CLAVE).cifrar("SECRETO");
        byte[] otra = new byte[32];
        otra[0] = 1;
        assertThrows(IllegalStateException.class,
                () -> new CifradorTotp(Base64.getEncoder().encodeToString(otra)).descifrar(cifrado));
        String alterado = cifrado.substring(0, cifrado.length() - 2) + (cifrado.endsWith("A=") ? "B=" : "A=");
        assertThrows(IllegalStateException.class, () -> new CifradorTotp(CLAVE).descifrar(alterado));
        assertThrows(IllegalStateException.class, () -> new CifradorTotp(CLAVE).descifrar("plano"));
    }

    @Test
    void sinClaveOConClaveCortaNoArranca() {
        assertThrows(IllegalStateException.class, () -> new CifradorTotp(""));
        assertThrows(IllegalStateException.class, () -> new CifradorTotp(Base64.getEncoder().encodeToString(new byte[16])));
        assertThrows(IllegalStateException.class, () -> new CifradorTotp("no-es-base64!"));
    }
}
