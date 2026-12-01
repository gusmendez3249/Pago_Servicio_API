package com.proyecto.servicios.controller.onboarding;

import com.proyecto.servicios.config.LimitadorTasa;
import com.proyecto.servicios.config.LoginRateLimitFilter;
import com.proyecto.servicios.dto.onboarding.DatosContactoDto;
import com.proyecto.servicios.exception.CampoInvalidoException;
import com.proyecto.servicios.exception.DemasiadosIntentosException;
import com.proyecto.servicios.model.GenericResponse;
import com.proyecto.servicios.repositorys.onboarding.ClienteRepository;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import java.time.Duration;
import java.util.Locale;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Consulta pública para avisar en vivo, durante el registro, si un correo ya tiene cuenta. Va por POST para que el
 * correo no quede en la URL ni en los registros de acceso, y tiene un límite por IP para que no sirva para revisar
 * correos en masa.
 */
@RestController
@RequestMapping("/api/v1/registro")
@Tag(name = "Registro", description = "Apoyos del formulario de registro")
public class CorreoDisponibleController {

    private final ClienteRepository clienteRepository;
    private final LimitadorTasa limitador;
    private final String encabezadoIp;
    private final int maxPorMinuto;

    public CorreoDisponibleController(ClienteRepository clienteRepository, LimitadorTasa limitador,
                                      @Value("${app.http.client-ip-header:}") String encabezadoIp,
                                      @Value("${app.registro.correo.max-por-minuto:15}") int maxPorMinuto) {
        this.clienteRepository = clienteRepository;
        this.limitador = limitador;
        this.encabezadoIp = encabezadoIp == null ? "" : encabezadoIp.trim();
        this.maxPorMinuto = maxPorMinuto;
    }

    @PostMapping(value = "/correo-disponible", consumes = MediaType.APPLICATION_JSON_VALUE,
            produces = MediaType.APPLICATION_JSON_VALUE)
    @Operation(summary = "¿El correo está libre?",
            description = "Público. Cuerpo {\"correo\": \"...\"}. Devuelve {disponible: true|false}. 400 si el correo no "
                    + "tiene formato válido y 429 si se excede el límite por IP.")
    public ResponseEntity<GenericResponse<Map<String, Boolean>>> consultar(@RequestBody Map<String, Object> cuerpo,
                                                                          HttpServletRequest request) {
        long segundos = limitador.registrar("correo|" + LoginRateLimitFilter.ipCliente(request, encabezadoIp),
                maxPorMinuto, Duration.ofMinutes(1));
        if (segundos > 0) {
            throw new DemasiadosIntentosException(segundos);
        }
        Object valor = cuerpo == null ? null : cuerpo.get("correo");
        String correo = valor instanceof String texto ? texto.trim().toLowerCase(Locale.ROOT) : "";
        if (correo.isEmpty() || correo.length() > 100 || !correo.matches(DatosContactoDto.PATRON_CORREO)) {
            throw new CampoInvalidoException("correo", "El correo electrónico debe tener un formato válido.");
        }
        boolean disponible = !clienteRepository.existsByCorreo(correo);
        return ResponseEntity.ok(GenericResponse.success("Consulta de correo", Map.of("disponible", disponible)));
    }
}
