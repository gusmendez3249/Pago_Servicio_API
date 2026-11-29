package com.proyecto.servicios.controller.onboarding;

import com.proyecto.servicios.dto.onboarding.LoginRequest;
import com.proyecto.servicios.dto.onboarding.LoginResponse;
import com.proyecto.servicios.dto.onboarding.VerificacionLoginRequest;
import com.proyecto.servicios.model.GenericResponse;
import com.proyecto.servicios.service.onboarding.AuthService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.media.Content;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.responses.ApiResponses;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import io.swagger.v3.oas.annotations.security.SecurityRequirement;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
@RequiredArgsConstructor
@Tag(name = "Autenticación", description = "Endpoint de inicio de sesión general con soporte para contraseña y Face ID biométrico")
public class AuthController {

    private final AuthService authService;

    @PostMapping(value = "/login", consumes = MediaType.APPLICATION_JSON_VALUE, produces = MediaType.APPLICATION_JSON_VALUE)
    @Operation(
            summary = "Primer paso del inicio de sesión: usuario y contraseña",
            description = "Valida usuario y contraseña. No entrega todavía la sesión: devuelve `data.segundoFactor` con un `desafio` para `POST /api/v1/auth/login/verificar`. Si el usuario aún no tiene app autenticadora, `segundoFactor.tipo` es ALTA_AUTENTICADOR y trae el `qr`, el `secreto` y la `uriAlta` para darla de alta. La sesión vence tras 5 minutos de inactividad."
    )
    @ApiResponses(value = {
            @ApiResponse(responseCode = "200", description = "Autenticación exitosa. Retorna el token de sesión (`token`, `tipoToken`, `expiraEnMinutos`), el `rol` y el estado `isLoggedIn`", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "400", description = "Bad Request. Validación del DTO (`codigo: 1`, mensaje `Datos no validos{campo=motivo}` y detalle en `data`): bandera desconocida, usuario con formato inválido, o falta la contraseña (bandera 1) / el Face ID (bandera 2). JSON mal formado o tipo de dato inválido: `codigo: 400`", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "401", description = "Unauthorized: Usuario inexistente, contraseña incorrecta o Face ID no coincide (mismo mensaje en todos los casos para no revelar qué usuarios existen)", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "403", description = "Forbidden: Credenciales correctas pero el cliente se encuentra inactivo o fue dado de baja", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "423", description = "Locked: Cuenta bloqueada 15 minutos tras 5 intentos fallidos consecutivos", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "413", description = "Payload Too Large: el cuerpo supera 64 KB", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "415", description = "Unsupported Media Type: envíe `Content-Type: application/json`", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "500", description = "Internal Server Error: Error interno del servidor durante la autenticación", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "503", description = "Service Unavailable: base de datos saturada o no disponible; incluye `Retry-After`", content = @Content(schema = @Schema(implementation = GenericResponse.class)))
    })
    public ResponseEntity<GenericResponse<LoginResponse>> login(@Valid @RequestBody LoginRequest request) {
        LoginResponse response = authService.login(request);
        return ResponseEntity.ok(GenericResponse.success(response.getMensaje(), response));
    }

    @PostMapping(value = "/login/verificar", consumes = MediaType.APPLICATION_JSON_VALUE, produces = MediaType.APPLICATION_JSON_VALUE)
    @Operation(
            summary = "Segundo paso del inicio de sesión: código de la app autenticadora",
            description = "Recibe el `desafio` que devolvió `POST /api/v1/auth/login` y el código de 6 dígitos de la app "
                    + "autenticadora (Google Authenticator, Microsoft Authenticator, Authy...). Con el código válido devuelve "
                    + "el token de sesión. El desafío vence en 5 minutos y admite 5 intentos; después hay que volver a "
                    + "escribir la contraseña. `401` con `data.motivo` CODIGO_INCORRECTO (y `intentosRestantes`) o DESAFIO_VENCIDO."
    )
    public ResponseEntity<GenericResponse<LoginResponse>> verificar(@Valid @RequestBody VerificacionLoginRequest request) {
        return ResponseEntity.ok(GenericResponse.success("Inicio de sesión exitoso", authService.verificar(request)));
    }

    @PostMapping(value = "/logout", produces = MediaType.APPLICATION_JSON_VALUE)
    @SecurityRequirement(name = "bearerAuth")
    @Operation(
            summary = "Cierre de sesión",
            description = "Cierra la sesión del dueño del token enviado en `Authorization: Bearer <token>`. No lleva cuerpo. Tras el cierre el token deja de servir de inmediato y hay que iniciar sesión de nuevo."
    )
    @ApiResponses(value = {
            @ApiResponse(responseCode = "200", description = "Sesión cerrada (`codigo: 0`, `data: null`)", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "401", description = "Unauthorized: falta el token, es inválido o la sesión ya expiró", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "403", description = "Forbidden: el cliente asociado se encuentra inactivo o fue dado de baja", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "500", description = "Internal Server Error: error interno del servidor", content = @Content(schema = @Schema(implementation = GenericResponse.class))),
            @ApiResponse(responseCode = "503", description = "Service Unavailable: base de datos saturada o no disponible; incluye `Retry-After`", content = @Content(schema = @Schema(implementation = GenericResponse.class)))
    })
    public ResponseEntity<GenericResponse<Void>> logout(
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authorization) {
        authService.logout(authorization);
        return ResponseEntity.ok(GenericResponse.success("Sesión cerrada", null));
    }
}


