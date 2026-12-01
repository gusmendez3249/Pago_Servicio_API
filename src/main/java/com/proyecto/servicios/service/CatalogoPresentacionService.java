package com.proyecto.servicios.service;

import com.proyecto.servicios.config.CatalogoProperties;
import com.proyecto.servicios.model.productos.ProductoResponse;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Completa al responder los campos calculados del catálogo (logoUrl, ayudaUrl, categoria).
 * No se persisten: dependen solo de la configuración y de los datos del producto.
 */
@Service
public class CatalogoPresentacionService {

    private final String baseImagenes;
    private final CatalogoProperties propiedades;

    public CatalogoPresentacionService(
            @Value("${gestopago.imagenes.base-url}") String baseImagenes,
            CatalogoProperties propiedades) {
        this.baseImagenes = quitarBarraFinal(baseImagenes);
        this.propiedades = propiedades;
    }

    public List<ProductoResponse> enriquecer(List<ProductoResponse> productos) {
        if (productos != null) {
            productos.forEach(this::enriquecer);
            completarDescripciones(productos);
        }
        return productos;
    }

    /**
     * Gesto Pago no envía descripción (legend) para algunos productos: se usa la de otro producto del mismo servicio
     * o, si no hay, la del servicio relacionado de la misma marca (p. ej. Telcel Datos toma la de Telcel).
     */
    private void completarDescripciones(List<ProductoResponse> productos) {
        Map<Integer, String> porServicio = new HashMap<>();
        for (ProductoResponse p : productos) {
            if (p.getIdServicio() != null && esDescripcionUtil(p)) {
                porServicio.putIfAbsent(p.getIdServicio(), p.getLegend());
            }
        }
        for (ProductoResponse p : productos) {
            if (esDescripcionUtil(p) || p.getIdServicio() == null) {
                continue;
            }
            Integer id = p.getIdServicio();
            for (int salto = 0; id != null && salto < 5; salto++) {
                String legend = porServicio.get(id);
                if (legend != null) {
                    p.setLegend(legend);
                    break;
                }
                id = propiedades.getServicioRelacionado().get(id);
            }
        }
    }

    /** Una descripción vacía o que solo repite el nombre del servicio (p. ej. «Telcel») no le sirve al cliente. */
    private static boolean esDescripcionUtil(ProductoResponse p) {
        String legend = p.getLegend() == null ? "" : p.getLegend().trim();
        String servicio = p.getServicio() == null ? "" : p.getServicio().trim();
        return !legend.isEmpty() && !legend.equalsIgnoreCase(servicio);
    }

    public ProductoResponse enriquecer(ProductoResponse producto) {
        Integer idServicio = producto.getIdServicio();
        producto.setLogoUrl(logoUrl(idServicio));
        producto.setAyudaUrl(idServicio != null && Boolean.TRUE.equals(producto.getShowAyuda())
                ? baseImagenes + "/referencias/" + idServicio + ".jpg"
                : null);
        producto.setCategoria(categoriaDe(producto.getTipoFront()));
        return producto;
    }

    /**
     * URL del logo del servicio; nula si no hay idServicio. Si el servicio no tiene logo en Gesto Pago y está
     * configurado un servicio relacionado de la misma marca, se usa el logo de ese (siguiendo la cadena).
     */
    public String logoUrl(Integer idServicio) {
        if (idServicio == null) {
            return null;
        }
        Integer id = idServicio;
        for (int salto = 0; salto < 5; salto++) {
            Integer relacionado = propiedades.getServicioRelacionado().get(id);
            if (relacionado == null || relacionado.equals(id)) {
                break;
            }
            id = relacionado;
        }
        return baseImagenes + "/servicios/" + id + ".png";
    }

    private String categoriaDe(Integer tipoFront) {
        String nombre = tipoFront == null ? null : propiedades.getCategorias().get(tipoFront);
        return nombre != null ? nombre : propiedades.getCategoriaPorDefecto();
    }

    private static String quitarBarraFinal(String url) {
        return url != null && url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
    }
}
