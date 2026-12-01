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
        // Se cambia un bit del texto cifrado (no del relleno Base64, que el decodificador puede ignorar)
        String prefijo = cifrado.substring(0, cifrado.indexOf(':') + 1);
        byte[] bytes = Base64.getDecoder().decode(cifrado.substring(prefijo.length()));
        bytes[bytes.length / 2] ^= 0x01;
        String alterado = prefijo + Base64.getEncoder().encodeToString(bytes);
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
