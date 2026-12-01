package com.proyecto.servicios.config;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

import java.util.HashMap;
import java.util.Map;

/**
 * Presentación del catálogo: Gesto Pago no envía nombres de categoría, por eso el mapa
 * tipoFront -> nombre legible es configurable ({@code app.catalogo.*}).
 */
@Data
@Component
@ConfigurationProperties(prefix = "app.catalogo")
public class CatalogoProperties {

    private Map<Integer, String> categorias = new HashMap<>();
    private String categoriaPorDefecto = "Otros servicios";

    /**
     * Servicio de la misma marca del que se toman el logo y la descripción cuando Gesto Pago no los tiene
     * (idServicio -> idServicio relacionado). P. ej. «Telcel Datos» (3584) no tiene logo ni descripción: usa los de
     * «Telcel» (3571), cuyo logo a su vez está en el servicio 133.
     */
    private Map<Integer, Integer> servicioRelacionado = new HashMap<>();
}
