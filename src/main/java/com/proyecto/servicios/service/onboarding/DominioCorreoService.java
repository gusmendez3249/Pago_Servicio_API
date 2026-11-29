package com.proyecto.servicios.service.onboarding;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import javax.naming.NameNotFoundException;
import javax.naming.NamingException;
import javax.naming.directory.Attribute;
import javax.naming.directory.Attributes;
import javax.naming.directory.InitialDirContext;
import java.util.Hashtable;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Verifica que el dominio de un correo exista y pueda recibir correo: tiene registro MX (que no sea el "MX nulo" de
 * RFC 7505) o, en su defecto, un registro A/AAAA. Así se rechazan errores como {@code gmial.con}.
 * <p>
 * Si el DNS no responde (timeout, red caída) se ACEPTA el correo: una falla de infraestructura no debe impedir el
 * registro. El resultado se guarda en memoria 1 hora.
 */
@Slf4j
@Service
public class DominioCorreoService {

    private static final long VIGENCIA_MS = 3_600_000;
    private static final int MAX_DOMINIOS = 5_000;

    private record Resultado(boolean valido, long expira) {
    }

    private final boolean habilitado;
    private final Map<String, Resultado> cache = new ConcurrentHashMap<>();

    public DominioCorreoService(@Value("${app.correo.verificar-dominio:true}") boolean habilitado) {
        this.habilitado = habilitado;
    }

    public boolean aceptaCorreo(String correo) {
        if (!habilitado || correo == null || correo.indexOf('@') < 0) {
            return true;
        }
        String dominio = correo.substring(correo.lastIndexOf('@') + 1).toLowerCase(Locale.ROOT);
        long ahora = System.currentTimeMillis();
        Resultado previo = cache.get(dominio);
        if (previo != null && previo.expira() > ahora) {
            return previo.valido();
        }
        Boolean valido = consultar(dominio);
        if (valido == null) {
            return true; // DNS sin respuesta: no se bloquea el registro
        }
        if (cache.size() > MAX_DOMINIOS) {
            cache.clear();
        }
        cache.put(dominio, new Resultado(valido, ahora + VIGENCIA_MS));
        return valido;
    }

    /** @return true si recibe correo, false si no, null si el DNS no respondió */
    Boolean consultar(String dominio) {
        Hashtable<String, String> entorno = new Hashtable<>();
        entorno.put("java.naming.factory.initial", "com.sun.jndi.dns.DnsContextFactory");
        entorno.put("com.sun.jndi.dns.timeout.initial", "1500");
        entorno.put("com.sun.jndi.dns.timeout.retries", "1");
        try {
            InitialDirContext dns = new InitialDirContext(entorno);
            try {
                Attributes mx = dns.getAttributes(dominio, new String[]{"MX"});
                Attribute registros = mx.get("MX");
                if (registros != null && registros.size() > 0) {
                    // MX nulo (RFC 7505): "0 ." declara que el dominio NO recibe correo
                    return !(registros.size() == 1 && String.valueOf(registros.get()).trim().matches("^0\\s+\\.?$"));
                }
                Attributes direcciones = dns.getAttributes(dominio, new String[]{"A", "AAAA"});
                return direcciones.size() > 0;
            } finally {
                dns.close();
            }
        } catch (NameNotFoundException exception) {
            return false;
        } catch (NamingException | RuntimeException exception) {
            log.warn("No se pudo verificar el dominio del correo en DNS; se acepta. causa={}",
                    exception.getClass().getSimpleName());
            return null;
        }
    }
}
