package com.proyecto.servicios.service.autenticador;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.ByteBuffer;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Locale;
import java.util.OptionalLong;

/**
 * Códigos de un solo uso basados en tiempo (TOTP, RFC 6238) compatibles con Google Authenticator, Microsoft
 * Authenticator, Authy y similares: HMAC-SHA1, 6 dígitos, intervalos de 30 segundos.
 */
public final class Totp {

    public static final int DIGITOS = 6;
    public static final int SEGUNDOS_POR_PASO = 30;
    /** Intervalos de tolerancia antes y después del actual (reloj del teléfono desfasado hasta ±30 s). */
    static final int TOLERANCIA = 1;
    private static final int BYTES_SECRETO = 20;
    private static final String BASE32 = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
    private static final SecureRandom ALEATORIO = new SecureRandom();

    private Totp() {
    }

    /** Secreto nuevo de 160 bits en Base32 (lo que la app autenticadora recibe en el QR). */
    public static String generarSecreto() {
        byte[] bytes = new byte[BYTES_SECRETO];
        ALEATORIO.nextBytes(bytes);
        return base32(bytes);
    }

    public static long pasoActual(long epochMillis) {
        return Math.floorDiv(epochMillis, SEGUNDOS_POR_PASO * 1000L);
    }

    /** Código de 6 dígitos para un intervalo dado. */
    public static String codigo(String secretoBase32, long paso) {
        try {
            Mac mac = Mac.getInstance("HmacSHA1");
            mac.init(new SecretKeySpec(desdeBase32(secretoBase32), "HmacSHA1"));
            byte[] hash = mac.doFinal(ByteBuffer.allocate(8).putLong(paso).array());
            int desplazamiento = hash[hash.length - 1] & 0x0F;
            int binario = ((hash[desplazamiento] & 0x7F) << 24)
                    | ((hash[desplazamiento + 1] & 0xFF) << 16)
                    | ((hash[desplazamiento + 2] & 0xFF) << 8)
                    | (hash[desplazamiento + 3] & 0xFF);
            return String.format(Locale.ROOT, "%0" + DIGITOS + "d", binario % 1_000_000);
        } catch (GeneralSecurityException exception) {
            throw new IllegalStateException("HmacSHA1 no disponible", exception);
        }
    }

    /**
     * Verifica el código en el intervalo actual ±1. Solo acepta intervalos POSTERIORES a {@code ultimoPasoUsado}: un
     * código ya usado (o uno anterior) no vuelve a servir.
     *
     * @return el intervalo aceptado, o vacío si el código no es válido
     */
    public static OptionalLong verificar(String secretoBase32, String codigo, Long ultimoPasoUsado, long epochMillis) {
        if (secretoBase32 == null || codigo == null || !codigo.matches("^[0-9]{" + DIGITOS + "}$")) {
            return OptionalLong.empty();
        }
        long actual = pasoActual(epochMillis);
        long acepta = -1;
        for (long paso = actual - TOLERANCIA; paso <= actual + TOLERANCIA; paso++) {
            boolean nuevo = ultimoPasoUsado == null || paso > ultimoPasoUsado;
            // Comparación en tiempo constante; se recorre toda la ventana aunque ya haya coincidencia
            if (MessageDigest.isEqual(codigo(secretoBase32, paso).getBytes(), codigo.getBytes()) && nuevo && acepta < 0) {
                acepta = paso;
            }
        }
        return acepta < 0 ? OptionalLong.empty() : OptionalLong.of(acepta);
    }

    /** URI {@code otpauth://} que codifica el QR de alta. */
    public static String uriAlta(String emisor, String cuenta, String secretoBase32) {
        String etiqueta = codificar(emisor) + ":" + codificar(cuenta);
        return "otpauth://totp/" + etiqueta + "?secret=" + secretoBase32 + "&issuer=" + codificar(emisor)
                + "&algorithm=SHA1&digits=" + DIGITOS + "&period=" + SEGUNDOS_POR_PASO;
    }

    private static String codificar(String texto) {
        return java.net.URLEncoder.encode(texto, java.nio.charset.StandardCharsets.UTF_8).replace("+", "%20");
    }

    static String base32(byte[] datos) {
        StringBuilder salida = new StringBuilder();
        int buffer = 0;
        int bits = 0;
        for (byte b : datos) {
            buffer = (buffer << 8) | (b & 0xFF);
            bits += 8;
            while (bits >= 5) {
                salida.append(BASE32.charAt((buffer >> (bits - 5)) & 0x1F));
                bits -= 5;
            }
        }
        if (bits > 0) {
            salida.append(BASE32.charAt((buffer << (5 - bits)) & 0x1F));
        }
        return salida.toString();
    }

    static byte[] desdeBase32(String texto) {
        String limpio = texto.replace("=", "").replace(" ", "").toUpperCase(Locale.ROOT);
        ByteBuffer salida = ByteBuffer.allocate(limpio.length() * 5 / 8);
        int buffer = 0;
        int bits = 0;
        for (char c : limpio.toCharArray()) {
            int valor = BASE32.indexOf(c);
            if (valor < 0) {
                throw new IllegalArgumentException("Secreto Base32 inválido");
            }
            buffer = (buffer << 5) | valor;
            bits += 5;
            if (bits >= 8) {
                salida.put((byte) (buffer >> (bits - 8)));
                bits -= 8;
            }
        }
        return salida.array();
    }
}
