package com.proyecto.servicios.controller.onboarding;

import com.proyecto.servicios.catalogo.CatalogosPerfil;
import com.proyecto.servicios.model.GenericResponse;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

/** Catálogos públicos del registro: ocupaciones y rangos de ingreso mensual. */
@RestController
@RequestMapping("/api/v1/cat")
@Tag(name = "Catálogos", description = "Catálogos del registro de clientes")
public class CatalogosPerfilController {

    @GetMapping(value = "/ocupaciones", produces = MediaType.APPLICATION_JSON_VALUE)
    @Operation(summary = "Ocupaciones", description = "Lista para el buscador de ocupación del registro (hasta 60 caracteres cada una).")
    public ResponseEntity<GenericResponse<List<String>>> ocupaciones() {
        return ResponseEntity.ok(GenericResponse.success("Ocupaciones", CatalogosPerfil.OCUPACIONES));
    }

    @GetMapping(value = "/rangos-ingreso", produces = MediaType.APPLICATION_JSON_VALUE)
    @Operation(summary = "Rangos de ingreso mensual", description = "Código y etiqueta de cada rango, de menor a mayor.")
    public ResponseEntity<GenericResponse<List<Map<String, String>>>> rangosIngreso() {
        return ResponseEntity.ok(GenericResponse.success("Rangos de ingreso", CatalogosPerfil.RANGOS_INGRESO.stream()
                .map(r -> Map.of("codigo", r.codigo(), "etiqueta", r.etiqueta()))
                .toList()));
    }
}
