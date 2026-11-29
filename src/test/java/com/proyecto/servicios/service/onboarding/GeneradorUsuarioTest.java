package com.proyecto.servicios.service.onboarding;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.Set;
import org.junit.jupiter.api.Test;

class GeneradorUsuarioTest {

    @Test
    void baseSinAcentosNiEspaciosYConLaEnieComoN() {
        assertEquals("laura.garcia", GeneradorUsuario.base("Laura", "García"));
        assertEquals("ines.delacruz", GeneradorUsuario.base("Inés", "De la Cruz"));
        assertEquals("nuria.nunez", GeneradorUsuario.base("Ñuria", "Núñez"));
    }

    @Test
    void cadaParteSeCortaA20LetrasYCumpleElPatronDeUsuario() {
        String base = GeneradorUsuario.base("Maximilianoalejandroo", "Hernandezgutierrezlopez");
        assertEquals("maximilianoalejandro.hernandezgutierrezlo", base);
        assertTrue(base.matches("^[A-Za-z0-9._-]{3,50}$"));
    }

    @Test
    void siEstaOcupadoAgregaElPrimerNumeroLibre() {
        Set<String> ocupados = Set.of("laura.garcia", "laura.garcia2");
        assertEquals("laura.garcia", GeneradorUsuario.unico("laura.garcia", u -> false));
        assertEquals("laura.garcia3", GeneradorUsuario.unico("laura.garcia", ocupados::contains));
    }
}
