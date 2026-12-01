package com.proyecto.servicios.controller.onboarding;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.proyecto.servicios.config.LimitadorTasa;
import com.proyecto.servicios.exception.CampoInvalidoException;
import com.proyecto.servicios.exception.DemasiadosIntentosException;
import com.proyecto.servicios.repositorys.onboarding.ClienteRepository;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

class CorreoDisponibleControllerTest {

    private final ClienteRepository repositorio = mock(ClienteRepository.class);
    private final LimitadorTasa limitador = mock(LimitadorTasa.class);
    private final CorreoDisponibleController controlador = new CorreoDisponibleController(repositorio, limitador, "", 15);

    @Test
    void correoRegistradoNoEstaDisponibleYSeComparaEnMinusculas() {
        when(repositorio.existsByCorreo("ana@gmail.com")).thenReturn(true);
        var r = controlador.consultar(Map.of("correo", " Ana@Gmail.com "), new MockHttpServletRequest());
        assertEquals(false, r.getBody().getData().get("disponible"));
    }

    @Test
    void correoNuevoEstaDisponible() {
        var r = controlador.consultar(Map.of("correo", "nuevo@gmail.com"), new MockHttpServletRequest());
        assertEquals(true, r.getBody().getData().get("disponible"));
    }

    @Test
    void correoMalFormadoEs400() {
        assertThrows(CampoInvalidoException.class,
                () -> controlador.consultar(Map.of("correo", "no-es-correo"), new MockHttpServletRequest()));
    }

    @Test
    void pasarseDelLimitePorIpEs429() {
        when(limitador.registrar(anyString(), anyInt(), any())).thenReturn(30L);
        assertThrows(DemasiadosIntentosException.class,
                () -> controlador.consultar(Map.of("correo", "a@gmail.com"), new MockHttpServletRequest()));
    }
}
