package com.proyecto.servicios.validation;

import com.proyecto.servicios.dto.onboarding.FiltrosClienteDto;
import com.proyecto.servicios.dto.onboarding.LayawayClienteRequest;
import jakarta.validation.ConstraintValidator;
import jakarta.validation.ConstraintValidatorContext;

public class OperacionClienteValidaValidator implements ConstraintValidator<OperacionClienteValida, LayawayClienteRequest> {

    @Override
    public boolean isValid(LayawayClienteRequest request, ConstraintValidatorContext context) {
        Integer bandera = request == null ? null : request.getBandera();
        if (bandera == null || bandera < 1 || bandera > 4) {
            return true; // la bandera ausente o fuera de rango ya la reportan @NotNull / @Min / @Max
        }
        Errores errores = new Errores(context);
        String operacion = switch (bandera) {
            case 1 -> "INSERTAR (bandera = 1)";
            case 2 -> "ACTUALIZAR (bandera = 2)";
            case 3 -> "ELIMINAR / BAJA LÓGICA (bandera = 3)";
            default -> "CONSULTAR (bandera = 4)";
        };

        // El ID interno nunca se usa: se rechaza en lugar de ignorarlo (en una consulta devolvería todos los clientes)
        Long clienteId = request.getClienteId();
        if (clienteId != null && !(bandera == 1 && clienteId == 0)) {
            errores.agregar("clienteId", bandera == 1
                    ? "Para la operación INSERTAR (bandera = 1), el clienteId debe ser nulo o 0. No se permite enviar un ID preexistente o arbitrario."
                    : "El clienteId ya no se utiliza. Para la operación " + operacion + " identifique al cliente con el objeto 'filtros' (curp, rfc o numeroCuenta).");
        }

        if (request.getPagina() != null && bandera != 4) {
            errores.agregar("pagina", "El campo 'pagina' solo se usa en la operación CONSULTAR (bandera = 4).");
        }

        switch (bandera) {
            case 1 -> {
                if (request.getFiltros() != null) {
                    errores.agregar("filtros", "Para la operación INSERTAR (bandera = 1) no se usa el objeto 'filtros'.");
                }
                obligatoria(errores, request.getDatosPersonales(), "datosPersonales", "Los datos personales son obligatorios para el registro (bandera = 1).");
                obligatoria(errores, request.getDatosContacto(), "datosContacto", "Los datos de contacto son obligatorios para el registro (bandera = 1).");
                obligatoria(errores, request.getDomicilio(), "domicilio", "El domicilio es obligatorio para el registro (bandera = 1).");
                obligatoria(errores, request.getInformacionLaboral(), "informacionLaboral", "La información laboral es obligatoria para el registro (bandera = 1).");
                validarIdentidad(errores, request.getDatosPersonales());
            }
            case 2, 3 -> validarLlaves(errores, request.getFiltros(), operacion);
            default -> {
                // Consulta: solo 'filtros'. Ignorar otra sección devolvería todos los clientes como si no hubiera filtro
                String mensaje = "Para la consulta (bandera = 4) envíe únicamente el objeto 'filtros' (curp, rfc, numeroCuenta) o ninguno para obtener todos los clientes.";
                prohibida(errores, request.getDatosPersonales(), "datosPersonales", mensaje);
                prohibida(errores, request.getDatosContacto(), "datosContacto", mensaje);
                prohibida(errores, request.getDomicilio(), "domicilio", mensaje);
                prohibida(errores, request.getInformacionLaboral(), "informacionLaboral", mensaje);
                prohibida(errores, request.getLoginCredenciales(), "loginCredenciales", mensaje);
            }
        }
        return errores.ninguno();
    }

    /** Actualizar o dar de baja exige identificar a UN cliente con el valor COMPLETO de al menos una llave. */
    private static void validarLlaves(Errores errores, FiltrosClienteDto filtros, String operacion) {
        if (filtros == null || filtros.estaVacio()) {
            errores.agregar("filtros", "Para la operación " + operacion + " identifique al cliente con el objeto 'filtros' (curp, rfc o numeroCuenta).");
            return;
        }
        if ((filtros.getCurp() != null && filtros.getCurp().length() != 18)
                || (filtros.getRfc() != null && filtros.getRfc().length() < 12)
                || (filtros.getNumeroCuenta() != null && filtros.getNumeroCuenta().length() < 12)) {
            errores.agregar("filtros", "Para la operación " + operacion + " use el valor COMPLETO de la llave: curp de 18 caracteres, rfc de 12 o 13 y numeroCuenta de 12 dígitos.");
        }
    }

    private static void obligatoria(Errores errores, Object seccion, String campo, String mensaje) {
        if (seccion == null) {
            errores.agregar(campo, mensaje);
        }
    }

    private static void prohibida(Errores errores, Object seccion, String campo, String mensaje) {
        if (seccion != null) {
            errores.agregar(campo, mensaje);
        }
    }

    /** Acumula los incumplimientos, cada uno asociado al campo que lo provoca. */
    private static final class Errores {
        private final ConstraintValidatorContext context;
        private boolean hay;

        Errores(ConstraintValidatorContext context) {
            this.context = context;
        }

        void agregar(String campo, String mensaje) {
            if (!hay) {
                context.disableDefaultConstraintViolation();
                hay = true;
            }
            context.buildConstraintViolationWithTemplate(mensaje).addPropertyNode(campo).addConstraintViolation();
        }

        boolean ninguno() {
            return !hay;
        }
    }

    /**
     * Registro: la CURP debe tener dígito verificador válido y coincidir con la fecha de nacimiento, el sexo y el RFC
     * capturados (antes se aceptaban datos de identidad contradictorios o un RFC genérico).
     */
    private static void validarIdentidad(Errores errores, com.proyecto.servicios.dto.onboarding.DatosPersonalesDto dp) {
        if (dp == null || dp.getCurp() == null) {
            return;
        }
        String curp = dp.getCurp().trim().toUpperCase(java.util.Locale.ROOT);
        if (curp.length() == 18 && !IdentidadCurp.digitoVerificadorValido(curp)) {
            errores.agregar("datosPersonales.curp", "El dígito verificador de la CURP no es válido.");
        }
        String fecha = IdentidadCurp.fechaCongruente(curp, dp.getFechaNacimiento());
        if (fecha != null) {
            errores.agregar("datosPersonales.fechaNacimiento", fecha);
        }
        String sexo = IdentidadCurp.sexoCongruente(curp, dp.getSexo());
        if (sexo != null) {
            errores.agregar("datosPersonales.sexo", sexo);
        }
        String rfcTexto = dp.getRfc() == null ? null : dp.getRfc().trim().toUpperCase(java.util.Locale.ROOT);
        String rfc = IdentidadCurp.rfcCongruente(curp, rfcTexto);
        if (rfc != null) {
            errores.agregar("datosPersonales.rfc", rfc);
        }
        validarCalculo(errores, dp, curp, rfcTexto);
    }

    /**
     * La CURP y el RFC no se escriben a mano: sus letras deben ser las que salen del nombre y los apellidos, y la
     * entidad de nacimiento de la CURP debe corresponder a la nacionalidad (extranjero = NE).
     */
    private static void validarCalculo(Errores errores, com.proyecto.servicios.dto.onboarding.DatosPersonalesDto dp,
                                       String curp, String rfc) {
        String letras = CalculoIdentidad.letrasCurp(dp.getNombre(), dp.getSegundoNombre(), dp.getApellidoPaterno(),
                dp.getApellidoMaterno());
        String consonantes = CalculoIdentidad.consonantesCurp(dp.getNombre(), dp.getSegundoNombre(),
                dp.getApellidoPaterno(), dp.getApellidoMaterno());
        if (curp.length() == 18 && letras != null
                && (!curp.startsWith(letras) || !curp.substring(13, 16).equals(consonantes))) {
            errores.agregar("datosPersonales.curp",
                    "La CURP no corresponde al nombre y los apellidos capturados (debe ser la calculada).");
        }
        if (curp.length() == 18) {
            String entidad = curp.substring(11, 13);
            boolean mexicana = "MEXICANA".equalsIgnoreCase(dp.getNacionalidad() == null ? "" : dp.getNacionalidad().trim());
            if (!CalculoIdentidad.ENTIDADES.contains(entidad)) {
                errores.agregar("datosPersonales.curp", "La entidad de nacimiento de la CURP no es válida.");
            } else if (!mexicana && dp.getNacionalidad() != null
                    && !CalculoIdentidad.NACIDO_EN_EL_EXTRANJERO.equals(entidad)) {
                errores.agregar("datosPersonales.nacionalidad",
                        "Con nacionalidad extranjera el estado de nacimiento es «Nací en el extranjero» (NE en la CURP).");
            }
        }
        String letrasRfc = CalculoIdentidad.letrasRfc(dp.getNombre(), dp.getSegundoNombre(), dp.getApellidoPaterno(),
                dp.getApellidoMaterno());
        if (rfc != null && rfc.length() == 13 && letrasRfc != null && !rfc.startsWith(letrasRfc)) {
            errores.agregar("datosPersonales.rfc",
                    "El RFC no corresponde al nombre y los apellidos capturados (debe ser el calculado).");
        }
    }
}
