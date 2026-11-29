package com.proyecto.servicios.dto.onboarding;

import io.swagger.v3.oas.annotations.media.Schema;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * Segundo paso del inicio de sesión. La contraseña ya fue válida; falta el código de 6 dígitos de la app
 * autenticadora en {@code POST /api/v1/auth/login/verificar}. Si el usuario aún no tiene app, se incluyen el QR y el
 * secreto para darla de alta (solo en ese caso).
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Desafío del segundo factor")
public class SegundoFactorResponse {

    @Schema(description = "AUTENTICADOR: pedir el código. ALTA_AUTENTICADOR: primero escanear el QR y luego pedir el código.",
            example = "AUTENTICADOR")
    private String tipo;

    @Schema(description = "Desafío de un solo uso para el segundo paso (vence en 5 minutos)")
    private String desafio;

    @Schema(description = "Segundos de vigencia del desafío", example = "300")
    private Integer expiraEnSegundos;

    @Schema(description = "Solo en ALTA_AUTENTICADOR: QR en PNG como data URI")
    private String qr;

    @Schema(description = "Solo en ALTA_AUTENTICADOR: clave para escribirla a mano en la app")
    private String secreto;

    @Schema(description = "Solo en ALTA_AUTENTICADOR: URI otpauth:// (abre la app autenticadora en el teléfono)")
    private String uriAlta;
}
