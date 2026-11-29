package com.proyecto.servicios.dto.onboarding;

import io.swagger.v3.oas.annotations.media.Schema;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

/** Estado, municipio y colonias de un código postal (catálogo SEPOMEX de Correos de México). */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Datos de un código postal de México")
public class CodigoPostalResponse {

    @Schema(example = "37800")
    private String codigoPostal;

    @Schema(example = "Guanajuato")
    private String estado;

    @Schema(example = "Dolores Hidalgo Cuna de la Independencia Nacional")
    private String municipio;

    @Schema(description = "Colonias (asentamientos) del código postal, en orden alfabético")
    private List<String> colonias;
}
