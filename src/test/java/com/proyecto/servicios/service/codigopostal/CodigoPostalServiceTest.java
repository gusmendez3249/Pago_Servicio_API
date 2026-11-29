package com.proyecto.servicios.service.codigopostal;

import com.proyecto.servicios.dto.onboarding.CodigoPostalResponse;
import com.proyecto.servicios.exception.ProveedorNoDisponibleException;
import com.proyecto.servicios.exception.RecursoNoEncontradoException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.List;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.client.ExpectedCount.once;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class CodigoPostalServiceTest {

    private MockRestServiceServer servidor;
    private CodigoPostalService servicio;
    private final AtomicLong ahora = new AtomicLong(1_000_000);

    @BeforeEach
    void setUp() {
        RestClient.Builder builder = RestClient.builder().baseUrl("https://cp.test/mx/cp");
        servidor = MockRestServiceServer.bindTo(builder).build();
        servicio = new CodigoPostalService(builder.build(), ahora::get);
    }

    @Test
    void devuelveEstadoMunicipioYColoniasOrdenadasSinRepetir_YUsaLaCache() {
        servidor.expect(once(), requestTo("https://cp.test/mx/cp/37800")).andRespond(withSuccess("""
                {"cp":"37800","estado":"Guanajuato","municipio":"Dolores Hidalgo","asentamientos":[
                 {"nombre":"Centro","tipo":"Colonia"},{"nombre":"Arboledas","tipo":"Colonia"},{"nombre":"Centro"}]}""",
                MediaType.APPLICATION_JSON));

        CodigoPostalResponse r = servicio.consultar("37800");
        assertEquals("Guanajuato", r.getEstado());
        assertEquals("Dolores Hidalgo", r.getMunicipio());
        assertEquals(List.of("Arboledas", "Centro"), r.getColonias());
        assertSame(r, servicio.consultar("37800"), "la segunda consulta sale de la caché");
        servidor.verify();
    }

    @Test
    void codigoInexistente_404_YCodigoMalFormado_400() {
        servidor.expect(once(), requestTo("https://cp.test/mx/cp/99999")).andRespond(withStatus(HttpStatus.NOT_FOUND));
        assertThrows(RecursoNoEncontradoException.class, () -> servicio.consultar("99999"));
        assertThrows(RecursoNoEncontradoException.class, () -> servicio.consultar("99999"));
        assertThrows(IllegalArgumentException.class, () -> servicio.consultar("3780"));
        assertThrows(IllegalArgumentException.class, () -> servicio.consultar("3780a"));
        servidor.verify();
    }

    @Test
    void proveedorCaido_503SinGuardarEnCache() {
        servidor.expect(requestTo("https://cp.test/mx/cp/06700")).andRespond(withStatus(HttpStatus.BAD_GATEWAY));
        assertThrows(ProveedorNoDisponibleException.class, () -> servicio.consultar("06700"));
    }
}
