package com.proyecto.servicios.dto.onboarding;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import lombok.AllArgsConstructor;
import lombok.Data;
import lombok.NoArgsConstructor;

/** Segundo paso del inicio de sesión: desafío recibido en el login y código de la app autenticadora. */
@Data
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Código de la app autenticadora para completar el inicio de sesión")
public class VerificacionLoginRequest {

    @Schema(description = "Desafío devuelto por POST /api/v1/auth/login")
    @NotBlank(message = "El desafío es obligatorio")
    @Pattern(regexp = "^[A-Za-z0-9_-]{20,100}$", message = "El desafío no es válido")
    private String desafio;

    @Schema(description = "Código de 6 dígitos de la app autenticadora", example = "123456")
    @NotBlank(message = "El código es obligatorio")
    @Pattern(regexp = "^[0-9]{6}$", message = "El código tiene 6 dígitos")
    private String codigo;
}
