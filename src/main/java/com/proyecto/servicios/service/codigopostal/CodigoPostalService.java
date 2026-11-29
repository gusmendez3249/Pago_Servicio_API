package com.proyecto.servicios.service.codigopostal;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.proyecto.servicios.dto.onboarding.CodigoPostalResponse;
import com.proyecto.servicios.exception.ProveedorNoDisponibleException;
import com.proyecto.servicios.exception.RecursoNoEncontradoException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.concurrent.ConcurrentHashMap;
import java.util.function.LongSupplier;
import java.util.regex.Pattern;

/**
 * Consulta un código postal en la API pública de Postali (datos del catálogo SEPOMEX, sin llave) y guarda el resultado
 * en memoria: los códigos postales casi no cambian, así que cada uno se consulta como máximo una vez por semana.
 */
@Slf4j
@Service
public class CodigoPostalService {

    private static final Pattern CODIGO_POSTAL = Pattern.compile("^[0-9]{5}$");
    private static final long VIGENCIA_MS = 7L * 24 * 3_600_000;
    private static final long VIGENCIA_NO_EXISTE_MS = 24L * 3_600_000;
    private static final int MAX_ENTRADAS = 20_000;

    @JsonIgnoreProperties(ignoreUnknown = true)
    record Asentamiento(String nombre) {
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    record RespuestaPostali(String cp, String estado, String municipio, List<Asentamiento> asentamientos) {
    }

    private record Entrada(CodigoPostalResponse datos, long expira) {
    }

    private final RestClient cliente;
    private final Map<String, Entrada> cache = new ConcurrentHashMap<>();
    private LongSupplier reloj = System::currentTimeMillis;

    @Autowired
    public CodigoPostalService(@Value("${app.codigo-postal.url:https://postali.app/api/v1/mx/cp}") String url) {
        SimpleClientHttpRequestFactory fabrica = new SimpleClientHttpRequestFactory();
        fabrica.setConnectTimeout(3_000);
        fabrica.setReadTimeout(4_000);
        this.cliente = RestClient.builder().baseUrl(url).requestFactory(fabrica).build();
    }

    CodigoPostalService(RestClient cliente, LongSupplier reloj) {
        this.cliente = cliente;
        this.reloj = reloj;
    }

    /**
     * @throws IllegalArgumentException      400 si no son 5 dígitos
     * @throws RecursoNoEncontradoException  404 si el código postal no existe
     * @throws ProveedorNoDisponibleException 503 si la API pública no responde
     */
    public CodigoPostalResponse consultar(String codigoPostal) {
        if (codigoPostal == null || !CODIGO_POSTAL.matcher(codigoPostal).matches()) {
            throw new IllegalArgumentException("El código postal tiene 5 dígitos");
        }
        long ahora = reloj.getAsLong();
        Entrada previa = cache.get(codigoPostal);
        if (previa != null && previa.expira() > ahora) {
            return existente(previa.datos());
        }

        CodigoPostalResponse datos = consultarProveedor(codigoPostal);
        if (cache.size() > MAX_ENTRADAS) {
            cache.clear();
        }
        cache.put(codigoPostal, new Entrada(datos, ahora + (datos == null ? VIGENCIA_NO_EXISTE_MS : VIGENCIA_MS)));
        return existente(datos);
    }

    private static CodigoPostalResponse existente(CodigoPostalResponse datos) {
        if (datos == null) {
            throw new RecursoNoEncontradoException("No encontramos ese código postal.");
        }
        return datos;
    }

    /** @return los datos, o null si el código postal no existe */
    private CodigoPostalResponse consultarProveedor(String codigoPostal) {
        RespuestaPostali respuesta;
        try {
            respuesta = cliente.get().uri("/{cp}", codigoPostal).retrieve().body(RespuestaPostali.class);
        } catch (HttpClientErrorException.NotFound exception) {
            return null;
        } catch (RestClientException exception) {
            log.warn("La API de códigos postales no respondió. causa={}", exception.getClass().getSimpleName());
            throw new ProveedorNoDisponibleException("El catálogo de códigos postales no está disponible.",
                    HttpStatus.SERVICE_UNAVAILABLE);
        }
        if (respuesta == null || respuesta.estado() == null || respuesta.municipio() == null) {
            return null;
        }
        List<String> colonias = respuesta.asentamientos() == null ? List.of() : respuesta.asentamientos().stream()
                .map(Asentamiento::nombre)
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(nombre -> !nombre.isEmpty())
                .distinct()
                .sorted(String.CASE_INSENSITIVE_ORDER)
                .toList();
        return CodigoPostalResponse.builder()
                .codigoPostal(codigoPostal)
                .estado(respuesta.estado().trim())
                .municipio(respuesta.municipio().trim())
                .colonias(colonias)
                .build();
    }
}
