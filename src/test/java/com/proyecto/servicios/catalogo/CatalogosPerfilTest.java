package com.proyecto.servicios.catalogo;

import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.util.HashSet;

import static org.junit.jupiter.api.Assertions.*;

class CatalogosPerfilTest {

    @Test
    void ocupaciones_SinRepetidas_YDeHasta60Caracteres() {
        assertEquals(CatalogosPerfil.OCUPACIONES.size(), new HashSet<>(CatalogosPerfil.OCUPACIONES).size());
        assertTrue(CatalogosPerfil.OCUPACIONES.stream().allMatch(o -> o.length() <= CatalogosPerfil.OCUPACION_MAX));
    }

    @Test
    void laOcupacionSeReconoceSinImportarAcentosNiMayusculas() {
        assertEquals("Médico", CatalogosPerfil.ocupacion("  MEDICO ").orElseThrow());
        assertTrue(CatalogosPerfil.ocupacion("Astronauta").isEmpty());
        assertTrue(CatalogosPerfil.ocupacion(null).isEmpty());
    }

    @Test
    void rangosContinuos_YValorRepresentativo() {
        var rangos = CatalogosPerfil.RANGOS_INGRESO;
        for (int i = 1; i < rangos.size(); i++) {
            assertEquals(rangos.get(i - 1).maximo().add(BigDecimal.ONE), rangos.get(i).minimo(), rangos.get(i).codigo());
        }
        assertEquals(new BigDecimal("15000.00"), CatalogosPerfil.rangoIngreso("10001_15000").orElseThrow().representativo());
        assertEquals(new BigDecimal("100001.00"), CatalogosPerfil.rangoIngreso("MAS_100000").orElseThrow().representativo());
        assertTrue(CatalogosPerfil.rangoIngreso("X").isEmpty());
    }
}
