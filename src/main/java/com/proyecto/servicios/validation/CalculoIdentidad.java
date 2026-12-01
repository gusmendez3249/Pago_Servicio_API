package com.proyecto.servicios.validation;

import java.text.Normalizer;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Parte de la CURP y del RFC que sale del nombre (Instructivo Normativo de la CURP de RENAPO y reglas del SAT para
 * personas físicas). Es la misma regla que calculan la web y el móvil: el registro solo acepta la CURP y el RFC que
 * corresponden a los datos capturados, así que no se pueden escribir a mano otros distintos.
 */
public final class CalculoIdentidad {

    /** Claves de entidad de la CURP (posiciones 12 y 13); NE = nacido en el extranjero. */
    public static final Set<String> ENTIDADES = Set.of("AS", "BC", "BS", "CC", "CL", "CM", "CS", "CH", "DF", "DG",
            "GT", "GR", "HG", "JC", "MC", "MN", "MS", "NT", "NL", "OC", "PL", "QT", "QR", "SP", "SL", "SR", "TC", "TS",
            "TL", "VZ", "YN", "ZS", "NE");

    public static final String NACIDO_EN_EL_EXTRANJERO = "NE";

    private static final Set<String> PARTICULAS = Set.of("DA", "DAS", "DE", "DEL", "DER", "DI", "DIE", "DD", "EL",
            "LA", "LOS", "LAS", "LE", "LES", "MAC", "MC", "VAN", "VON", "Y");
    private static final Set<String> NOMBRES_COMUNES = Set.of("MARIA", "MA", "JOSE", "J");
    private static final Set<String> ALTISONANTES_CURP = Set.of(("BACA BAKA BUEI BUEY CACA CACO CAGA CAGO CAKA CAKO "
            + "COGE COGI COJA COJE COJI COJO COLA CULO FALO FETO GETA GUEI GUEY JETA JOTO KACA KACO KAGA KAGO KAKA KAKO "
            + "KOGE KOGI KOJA KOJE KOJI KOJO KOLA KULO LILO LOCA LOCO LOKA LOKO MAME MAMO MEAR MEAS MEON MIAR MION MOCO "
            + "MOKO MULA MULO NACA NACO PEDA PEDO PENE PIPI PITO POPO PUTA PUTO QULO RATA ROBA ROBE ROBO RUIN SENO TETA "
            + "VACA VAGA VAGO VAKA VUEI VUEY WUEI WUEY").split(" "));
    private static final Set<String> ALTISONANTES_RFC = Set.of(("BUEI BUEY CACA CACO CAGA CAGO CAKA CAKO COGE COJA "
            + "COJE COJI COJO CULO FETO GUEY JOTO KACA KACO KAGA KAGO KAKA KOGE KOJO KULO MAME MAMO MEAR MEAS MEON MION "
            + "MOCO MULA PEDA PEDO PENE PUTA PUTO QULO RATA RUIN").split(" "));
    private static final String VOCALES = "AEIOU";

    private CalculoIdentidad() {
    }

    /** Mayúsculas, sin acentos ni diéresis (la Ñ se conserva), solo letras y espacios simples. */
    static String normalizar(String texto) {
        if (texto == null) {
            return "";
        }
        String mayus = texto.toUpperCase(Locale.ROOT).replace('Ñ', '\u0001');
        String sinAcentos = Normalizer.normalize(mayus, Normalizer.Form.NFD).replaceAll("\\p{M}", "")
                .replace('\u0001', 'Ñ');
        return sinAcentos.replaceAll("[^A-ZÑ ]", "").replaceAll("\\s+", " ").trim();
    }

    /** Primera palabra que no es partícula ("DE LA CRUZ" → "CRUZ"). */
    static String palabraPrincipal(String texto) {
        List<String> palabras = Arrays.stream(normalizar(texto).split(" ")).filter(p -> !p.isEmpty()).toList();
        return palabras.stream().filter(p -> !PARTICULAS.contains(p)).findFirst()
                .orElse(palabras.isEmpty() ? "" : palabras.get(0));
    }

    /** Si el primer nombre es MARÍA o JOSÉ y hay segundo nombre, se usa el segundo. */
    static String nombreUsado(String nombre, String segundo) {
        String primero = palabraPrincipal(nombre);
        String otro = palabraPrincipal(segundo);
        return NOMBRES_COMUNES.contains(primero) && !otro.isEmpty() ? otro : primero;
    }

    private static char primeraVocalInterna(String p) {
        for (int i = 1; i < p.length(); i++) {
            if (VOCALES.indexOf(p.charAt(i)) >= 0) {
                return p.charAt(i);
            }
        }
        return 'X';
    }

    private static char primeraConsonanteInterna(String p) {
        for (int i = 1; i < p.length(); i++) {
            char c = p.charAt(i);
            if (VOCALES.indexOf(c) < 0) {
                return c == 'Ñ' ? 'X' : c;
            }
        }
        return 'X';
    }

    private static char sinEnie(char c) {
        return c == 'Ñ' ? 'X' : c;
    }

    /** Posiciones 1 a 4 de la CURP, o null si faltan el nombre o el apellido paterno. */
    public static String letrasCurp(String nombre, String segundoNombre, String paterno, String materno) {
        String p = palabraPrincipal(paterno);
        String m = palabraPrincipal(materno);
        String n = nombreUsado(nombre, segundoNombre);
        if (p.isEmpty() || n.isEmpty()) {
            return null;
        }
        String letras = "" + sinEnie(p.charAt(0)) + primeraVocalInterna(p) + (m.isEmpty() ? 'X' : sinEnie(m.charAt(0)))
                + sinEnie(n.charAt(0));
        return ALTISONANTES_CURP.contains(letras) ? letras.charAt(0) + "X" + letras.substring(2) : letras;
    }

    /** Posiciones 14 a 16 de la CURP (primeras consonantes internas), o null si faltan datos. */
    public static String consonantesCurp(String nombre, String segundoNombre, String paterno, String materno) {
        String p = palabraPrincipal(paterno);
        String m = palabraPrincipal(materno);
        String n = nombreUsado(nombre, segundoNombre);
        if (p.isEmpty() || n.isEmpty()) {
            return null;
        }
        return "" + primeraConsonanteInterna(p) + (m.isEmpty() ? 'X' : primeraConsonanteInterna(m))
                + primeraConsonanteInterna(n);
    }

    private static String dos(String texto) {
        return texto.length() >= 2 ? texto.substring(0, 2) : (texto + "XX").substring(0, 2);
    }

    /** Las 4 letras del RFC de persona física, o null si faltan datos. */
    public static String letrasRfc(String nombre, String segundoNombre, String paterno, String materno) {
        String p = palabraPrincipal(paterno);
        String m = palabraPrincipal(materno);
        String n = nombreUsado(nombre, segundoNombre);
        if (p.isEmpty() || n.isEmpty()) {
            return null;
        }
        String letras;
        if (m.isEmpty()) {
            letras = dos(p) + dos(n);
        } else if (p.length() <= 2) {
            letras = "" + p.charAt(0) + m.charAt(0) + dos(n);
        } else {
            letras = "" + p.charAt(0) + primeraVocalInterna(p) + m.charAt(0) + n.charAt(0);
        }
        return ALTISONANTES_RFC.contains(letras) ? letras.substring(0, 3) + "X" : letras;
    }
}
