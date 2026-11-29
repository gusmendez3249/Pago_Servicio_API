package com.proyecto.servicios.catalogo;

import java.math.BigDecimal;
import java.text.Normalizer;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * Catálogos del perfil laboral del registro. Son la única fuente: la web y el móvil los descargan
 * ({@code GET /api/v1/cat/ocupaciones} y {@code /rangos-ingreso}) y el backend valida contra ellos.
 */
public final class CatalogosPerfil {

    private CatalogosPerfil() {
    }

    /** Longitud máxima de una ocupación. */
    public static final int OCUPACION_MAX = 60;

    /** Ocupaciones frecuentes en México, en orden alfabético (cada una de hasta 60 caracteres). */
    public static final List<String> OCUPACIONES = List.of(
            "Abogado", "Actor o actriz", "Administrador", "Agente de ventas", "Agricultor", "Albañil",
            "Ama o amo de casa", "Analista de datos", "Analista financiero", "Arquitecto", "Artesano", "Artista",
            "Asesor de seguros", "Asistente administrativo", "Auditor", "Auxiliar contable", "Bombero", "Cajero",
            "Camarero o mesero", "Carpintero", "Chef o cocinero", "Chofer", "Científico", "Comerciante",
            "Community manager", "Comunicólogo", "Consultor", "Contador", "Costurero", "Dentista",
            "Desarrollador de software", "Diseñador gráfico", "Docente o profesor", "Economista", "Electricista",
            "Empleado de gobierno", "Empleado de mostrador", "Empresario", "Enfermero", "Estilista",
            "Estudiante", "Farmacéutico", "Fisioterapeuta", "Fotógrafo", "Ganadero", "Gerente",
            "Guardia de seguridad", "Herrero", "Ingeniero civil", "Ingeniero en sistemas", "Ingeniero industrial",
            "Ingeniero mecánico", "Investigador", "Jardinero", "Jubilado o pensionado", "Laboratorista",
            "Locutor", "Mecánico", "Médico", "Militar", "Músico", "Niñera", "Nutriólogo", "Obrero",
            "Odontólogo", "Operador de maquinaria", "Panadero", "Periodista", "Pescador", "Piloto", "Pintor",
            "Plomero", "Policía", "Programador", "Psicólogo", "Publicista", "Químico", "Recepcionista",
            "Recursos humanos", "Repartidor", "Secretario", "Servidor público", "Soldador", "Supervisor",
            "Técnico en sistemas", "Técnico en mantenimiento", "Trabajador del hogar", "Trabajador social",
            "Traductor", "Transportista", "Veterinario", "Vendedor", "Zapatero", "Otra ocupación");

    /** Rango de ingreso mensual (MXN). {@code maximo} nulo: sin límite superior. */
    public record RangoIngreso(String codigo, String etiqueta, BigDecimal minimo, BigDecimal maximo) {

        /** Valor representativo que se guarda en ingreso_mensual (el máximo del rango, o el mínimo si no tiene). */
        public BigDecimal representativo() {
            return maximo != null ? maximo : minimo;
        }
    }

    public static final List<RangoIngreso> RANGOS_INGRESO = List.of(
            rango("HASTA_1000", "Hasta $1,000", "0.01", "1000"),
            rango("1001_5000", "De $1,001 a $5,000", "1001", "5000"),
            rango("5001_10000", "De $5,001 a $10,000", "5001", "10000"),
            rango("10001_15000", "De $10,001 a $15,000", "10001", "15000"),
            rango("15001_25000", "De $15,001 a $25,000", "15001", "25000"),
            rango("25001_40000", "De $25,001 a $40,000", "25001", "40000"),
            rango("40001_60000", "De $40,001 a $60,000", "40001", "60000"),
            rango("60001_100000", "De $60,001 a $100,000", "60001", "100000"),
            rango("MAS_100000", "Más de $100,000", "100001", null));

    private static RangoIngreso rango(String codigo, String etiqueta, String minimo, String maximo) {
        return new RangoIngreso(codigo, etiqueta, new BigDecimal(minimo).setScale(2),
                maximo == null ? null : new BigDecimal(maximo).setScale(2));
    }

    private static final Map<String, String> OCUPACION_POR_CLAVE = OCUPACIONES.stream()
            .collect(Collectors.toUnmodifiableMap(CatalogosPerfil::clave, Function.identity()));
    private static final Map<String, RangoIngreso> RANGO_POR_CODIGO = RANGOS_INGRESO.stream()
            .collect(Collectors.toUnmodifiableMap(RangoIngreso::codigo, Function.identity()));

    /** Clave de comparación: sin acentos, en minúsculas y con espacios simples. */
    static String clave(String texto) {
        return Normalizer.normalize(texto, Normalizer.Form.NFD).replaceAll("\\p{M}", "")
                .toLowerCase(Locale.ROOT).trim().replaceAll("\\s+", " ");
    }

    /** La ocupación tal como aparece en el catálogo, si existe (sin importar acentos ni mayúsculas). */
    public static Optional<String> ocupacion(String texto) {
        return texto == null ? Optional.empty() : Optional.ofNullable(OCUPACION_POR_CLAVE.get(clave(texto)));
    }

    public static Optional<RangoIngreso> rangoIngreso(String codigo) {
        return codigo == null ? Optional.empty() : Optional.ofNullable(RANGO_POR_CODIGO.get(codigo));
    }
}
