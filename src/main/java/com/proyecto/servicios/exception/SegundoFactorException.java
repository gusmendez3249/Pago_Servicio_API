package com.proyecto.servicios.exception;

import com.proyecto.servicios.dto.onboarding.DetalleErrorPago;
import org.springframework.http.HttpStatus;

/** El segundo paso del inicio de sesión falló (código incorrecto o desafío vencido). Se responde 401. */
public class SegundoFactorException extends OnboardingException {

    public SegundoFactorException(String message, DetalleErrorPago detalle) {
        super(message, HttpStatus.UNAUTHORIZED, detalle);
    }
}
