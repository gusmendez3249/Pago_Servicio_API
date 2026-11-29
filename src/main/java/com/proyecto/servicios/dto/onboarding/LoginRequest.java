package com.proyecto.servicios.dto.onboarding;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class LoginRequest {

    @Schema(description = "Bandera de autenticación: solo 1 (contraseña). El segundo factor es la app autenticadora.", example = "1")
    @NotNull(message = "La bandera de autenticación es obligatoria (1 = Contraseña)")
    @Min(value = 1, message = "La bandera de autenticación solo permite el valor 1 (Contraseña)")
    @Max(value = 1, message = "La bandera de autenticación solo permite el valor 1 (Contraseña)")
    private Integer bandera;

    @Schema(description = "Nombre de usuario", example = "gustavo123")
    @NotBlank(message = "El nombre de usuario es SIEMPRE obligatorio")
    @Pattern(regexp = "^[A-Za-z0-9._-]{3,50}$", message = "El nombre de usuario debe tener de 3 a 50 caracteres: letras, números, punto, guion o guion bajo")
    private String username;

    @Schema(description = "Contraseña", example = "Password123!")
    @NotBlank(message = "La contraseña es obligatoria")
    @Size(max = 100, message = "La contraseña no puede superar los 100 caracteres")
    private String password;
}
