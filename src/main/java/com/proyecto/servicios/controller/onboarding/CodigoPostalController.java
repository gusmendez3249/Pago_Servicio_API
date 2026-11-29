package com.proyecto.servicios.controller.onboarding;

import com.proyecto.servicios.config.LimitadorTasa;
import com.proyecto.servicios.config.LoginRateLimitFilter;
import com.proyecto.servicios.dto.onboarding.CodigoPostalResponse;
import com.proyecto.servicios.exception.DemasiadosIntentosException;
import com.proyecto.servicios.model.GenericResponse;
import com.proyecto.servicios.service.codigopostal.CodigoPostalService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;

/** Consulta pública de códigos postales para autocompletar el domicilio en el registro. */
@RestController
@RequestMapping("/api/v1/cp")
@Tag(name = "Códigos postales", description = "Estado, municipio y colonias de un código postal (SEPOMEX)")
public class CodigoPostalController {

    private final CodigoPostalService servicio;
    private final LimitadorTasa limitador;
    private final String encabezadoIp;
    private final int maxPorMinuto;

    public CodigoPostalController(CodigoPostalService servicio, LimitadorTasa limitador,
                                  @Value("${app.http.client-ip-header:}") String encabezadoIp,
                                  @Value("${app.codigo-postal.max-por-minuto:30}") int maxPorMinuto) {
        this.servicio = servicio;
        this.limitador = limitador;
        this.encabezadoIp = encabezadoIp == null ? "" : encabezadoIp.trim();
        this.maxPorMinuto = maxPorMinuto;
    }

    @GetMapping(value = "/{codigoPostal}", produces = MediaType.APPLICATION_JSON_VALUE)
    @Operation(summary = "Consultar un código postal",
            description = "Público. Devuelve estado, municipio y colonias. 400 si no son 5 dígitos, 404 si no existe, "
                    + "429 si se excede el límite por IP y 503 si el catálogo no responde.")
    public ResponseEntity<GenericResponse<CodigoPostalResponse>> consultar(@PathVariable String codigoPostal,
                                                                           HttpServletRequest request) {
        long segundos = limitador.registrar("cp|" + LoginRateLimitFilter.ipCliente(request, encabezadoIp),
                maxPorMinuto, Duration.ofMinutes(1));
        if (segundos > 0) {
            throw new DemasiadosIntentosException(segundos);
        }
        return ResponseEntity.ok(GenericResponse.success("Código postal encontrado", servicio.consultar(codigoPostal)));
    }
}
