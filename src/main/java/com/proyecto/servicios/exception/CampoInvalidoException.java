package com.proyecto.servicios.exception;

import lombok.Getter;

/**
 * Un campo con formato correcto no pasó una verificación del servidor (p. ej. el dominio del correo no existe).
 * Se responde igual que un error de @Valid: 400, {@code codigo: 1} y el campo en {@code data}.
 */
@Getter
public class CampoInvalidoException extends RuntimeException {

    private final String campo;

    public CampoInvalidoException(String campo, String message) {
        super(message);
        this.campo = campo;
    }
}
