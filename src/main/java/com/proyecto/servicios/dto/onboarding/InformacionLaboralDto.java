package com.proyecto.servicios.dto.onboarding;

import io.swagger.v3.oas.annotations.media.Schema;
import com.proyecto.servicios.catalogo.CatalogosPerfil;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class InformacionLaboralDto {

    @AssertTrue(message = "Elige una ocupación del catálogo")
    @Schema(hidden = true)
    @com.fasterxml.jackson.annotation.JsonIgnore
    public boolean isOcupacionDelCatalogo() {
        return ocupacion == null || ocupacion.isBlank() || CatalogosPerfil.ocupacion(ocupacion).isPresent();
    }

    @AssertTrue(message = "Elige un rango de ingreso del catálogo")
    @Schema(hidden = true)
    @com.fasterxml.jackson.annotation.JsonIgnore
    public boolean isRangoIngresoDelCatalogo() {
        return rangoIngreso == null || rangoIngreso.isBlank() || CatalogosPerfil.rangoIngreso(rangoIngreso).isPresent();
    }

    @Schema(description = "Ocupación del catálogo GET /api/v1/cat/ocupaciones (hasta 60 caracteres)", example = "Desarrollador de software")
    @NotBlank(message = "La ocupación es obligatoria")
    @Size(max = CatalogosPerfil.OCUPACION_MAX, message = "La ocupación no puede superar los 60 caracteres")
    @Pattern(regexp = DomicilioDto.TEXTO_SEGURO, message = "La ocupación contiene caracteres no permitidos (control, < o >)")
    private String ocupacion;

    @Schema(description = "Nombre de la empresa empleadora", example = "Tech Corp")
    @NotBlank(message = "La empresa es obligatoria")
    @Size(max = 100, message = "La empresa no puede superar los 100 caracteres")
    @Pattern(regexp = DomicilioDto.TEXTO_SEGURO, message = "La empresa contiene caracteres no permitidos (control, < o >)")
    private String empresa;

    @Schema(description = "Rango de ingreso mensual: código del catálogo GET /api/v1/cat/rangos-ingreso", example = "10001_15000")
    @NotBlank(message = "El rango de ingreso mensual es obligatorio")
    @Pattern(regexp = "^[A-Z0-9_]{1,20}$", message = "El rango de ingreso mensual no es válido")
    private String rangoIngreso;

    @Schema(description = "Obsoleto: ya no se captura; el servidor guarda el valor representativo del rango", example = "15000.00", type = "number", format = "double", deprecated = true)
    @DecimalMin(value = "0.01", message = "El ingreso mensual debe ser mayor a cero")
    @Digits(integer = 12, fraction = 2, message = "El ingreso mensual no puede tener más de 2 posiciones decimales")
    private BigDecimal ingresoMensual;
}

