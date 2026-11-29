package com.proyecto.servicios.service.autenticador;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.util.Base64;

/**
 * Cifra el secreto TOTP antes de guardarlo (AES-256-GCM, IV aleatorio por registro). Con solo la base de datos no se
 * pueden generar códigos: también hace falta {@code APP_TOTP_CLAVE} (32 bytes en Base64).
 */
@Component
public class CifradorTotp {

    private static final String VERSION = "v1:";
    private static final int BYTES_IV = 12;
    private static final int BITS_ETIQUETA = 128;
    private static final SecureRandom ALEATORIO = new SecureRandom();

    private final SecretKeySpec clave;

    public CifradorTotp(@Value("${app.totp.clave:}") String claveBase64) {
        byte[] bytes;
        try {
            bytes = Base64.getDecoder().decode(claveBase64 == null ? "" : claveBase64.trim());
        } catch (IllegalArgumentException exception) {
            throw new IllegalStateException("APP_TOTP_CLAVE no es Base64 válido.", exception);
        }
        if (bytes.length != 32) {
            throw new IllegalStateException("APP_TOTP_CLAVE debe ser una clave de 32 bytes en Base64 "
                    + "(por ejemplo: openssl rand -base64 32).");
        }
        this.clave = new SecretKeySpec(bytes, "AES");
    }

    public String cifrar(String secreto) {
        try {
            byte[] iv = new byte[BYTES_IV];
            ALEATORIO.nextBytes(iv);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, clave, new GCMParameterSpec(BITS_ETIQUETA, iv));
            byte[] cifrado = cipher.doFinal(secreto.getBytes(StandardCharsets.UTF_8));
            return VERSION + Base64.getEncoder().encodeToString(
                    ByteBuffer.allocate(iv.length + cifrado.length).put(iv).put(cifrado).array());
        } catch (GeneralSecurityException exception) {
            throw new IllegalStateException("No se pudo cifrar el secreto del autenticador", exception);
        }
    }

    public String descifrar(String almacenado) {
        if (almacenado == null || !almacenado.startsWith(VERSION)) {
            throw new IllegalStateException("Secreto del autenticador con formato desconocido");
        }
        try {
            byte[] datos = Base64.getDecoder().decode(almacenado.substring(VERSION.length()));
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE, clave, new GCMParameterSpec(BITS_ETIQUETA, datos, 0, BYTES_IV));
            return new String(cipher.doFinal(datos, BYTES_IV, datos.length - BYTES_IV), StandardCharsets.UTF_8);
        } catch (GeneralSecurityException | IllegalArgumentException exception) {
            throw new IllegalStateException("No se pudo descifrar el secreto del autenticador", exception);
        }
    }
}
