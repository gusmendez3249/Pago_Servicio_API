package com.proyecto.servicios.service.onboarding;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

class DominioCorreoServiceTest {

    @Test
    void deshabilitado_AceptaTodo() {
        DominioCorreoService servicio = new DominioCorreoService(false);
        assertTrue(servicio.aceptaCorreo("ana@dominio-que-no-existe.invalid"));
    }

    @Test
    void dominioQueNoExiste_SeRechaza_YLaRespuestaSeGuarda() {
        int[] consultas = {0};
        DominioCorreoService servicio = new DominioCorreoService(true) {
            @Override
            Boolean consultar(String dominio) {
                consultas[0]++;
                return !dominio.equals("gmial.con");
            }
        };
        assertFalse(servicio.aceptaCorreo("ana@GMIAL.con"));
        assertFalse(servicio.aceptaCorreo("beto@gmial.con"));
        assertTrue(servicio.aceptaCorreo("ana@gmail.com"));
        assertEquals(2, consultas[0]);
    }

    @Test
    void sinRespuestaDelDns_SeAcepta() {
        DominioCorreoService servicio = new DominioCorreoService(true) {
            @Override
            Boolean consultar(String dominio) {
                return null;
            }
        };
        assertTrue(servicio.aceptaCorreo("ana@cualquiera.mx"));
    }
}
