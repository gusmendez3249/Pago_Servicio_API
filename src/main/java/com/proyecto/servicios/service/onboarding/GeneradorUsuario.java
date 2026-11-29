package com.proyecto.servicios.service.onboarding;

import java.security.SecureRandom;
import java.text.Normalizer;
import java.util.Locale;
import java.util.function.Predicate;

/**
 * Usuario de acceso que se asigna al registrarse: {@code nombre.apellidopaterno} en minúsculas, sin acentos, la ñ
 * como n y solo letras (máximo 20 por parte). Si ya está ocupado se le agrega un número: laura.garcia2,
 * laura.garcia3... La web y el móvil muestran la misma base antes de enviar.
 */
public final class GeneradorUsuario {

    static final int MAXIMO_POR_PARTE = 20;
    static final int INTENTOS_CONSECUTIVOS = 999;
    private static final SecureRandom AZAR = new SecureRandom();

    private GeneradorUsuario() {
    }

    static String letras(String texto) {
        if (texto == null) {
            return "";
        }
        String sinAcentos = Normalizer.normalize(texto.toLowerCase(Locale.ROOT), Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "");
        String soloLetras = sinAcentos.replaceAll("[^a-z]", "");
        return soloLetras.length() > MAXIMO_POR_PARTE ? soloLetras.substring(0, MAXIMO_POR_PARTE) : soloLetras;
    }

    /** {@code nombre.apellidopaterno}; si alguna parte queda vacía se usa "cliente". */
    public static String base(String nombre, String apellidoPaterno) {
        String n = letras(nombre);
        String a = letras(apellidoPaterno);
        if (n.isEmpty() || a.isEmpty()) {
            return "cliente";
        }
        return n + "." + a;
    }

    /**
     * La base si está libre; si no, la base con el primer número libre desde 2. El UNIQUE de la base de datos
     * cubre el caso de dos registros simultáneos.
     */
    public static String unico(String base, Predicate<String> ocupado) {
        if (!ocupado.test(base)) {
            return base;
        }
        for (int i = 2; i <= INTENTOS_CONSECUTIVOS; i++) {
            String candidato = base + i;
            if (!ocupado.test(candidato)) {
                return candidato;
            }
        }
        String candidato;
        do {
            candidato = base + (1000 + AZAR.nextInt(9_000_000));
        } while (ocupado.test(candidato));
        return candidato;
    }
}
