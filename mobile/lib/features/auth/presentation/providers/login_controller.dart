import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/mensajes_error.dart';
import '../../../../core/http/result.dart';
import '../../../../core/session/session_controller.dart';
import '../../domain/entities/segundo_factor.dart';
import '../../domain/entities/sesion_usuario.dart';
import 'auth_providers.dart';

enum EstadoLogin { inicial, cargando, codigo, verificando, exito, error }

class LoginState {
  const LoginState({
    this.estado = EstadoLogin.inicial,
    this.mensaje,
    this.erroresCampo = const {},
    this.segundoFactor,
  });

  final EstadoLogin estado;
  final String? mensaje;

  /// Claves: `username` y `password`.
  final Map<String, String> erroresCampo;

  /// Segundo paso pendiente (la contraseña ya fue correcta).
  final SegundoFactor? segundoFactor;

  bool get cargando => estado == EstadoLogin.cargando;
  bool get verificando => estado == EstadoLogin.verificando;
}

/// Motivo e intentos del `data` de un error del segundo paso.
({String? motivo, int? intentos}) _detalle(Failure fallo) {
  final d = fallo.data;
  if (d is Map) {
    final intentos = d['intentosRestantes'];
    return (
      motivo: d['motivo']?.toString(),
      intentos: intentos is num ? intentos.toInt() : null,
    );
  }
  return (motivo: null, intentos: null);
}

/// Mensaje amigable del segundo paso; nunca el texto del servidor.
String mensajeCodigo(Failure fallo) {
  final d = _detalle(fallo);
  if (d.motivo == 'CODIGO_INCORRECTO') {
    return d.intentos == 1
        ? 'El código no es correcto. Te queda 1 intento.'
        : 'El código no es correcto. Te quedan ${d.intentos ?? 'pocos'} intentos.';
  }
  if (d.motivo == 'DESAFIO_VENCIDO') {
    return 'El tiempo para escribir el código terminó. Escribe tu contraseña de nuevo.';
  }
  return mensajeDeFallo(fallo);
}

final loginControllerProvider =
    NotifierProvider<LoginController, LoginState>(LoginController.new);

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  void reiniciar() => state = const LoginState();

  void limpiarErrores() {
    if (state.estado == EstadoLogin.error || state.erroresCampo.isNotEmpty) {
      state = const LoginState();
    }
  }

  /// En el paso del código, borra el aviso anterior al escribir.
  void limpiarAvisoCodigo() {
    if (state.segundoFactor != null && state.mensaje != null) {
      state = LoginState(
        estado: EstadoLogin.codigo,
        segundoFactor: state.segundoFactor,
      );
    }
  }

  /// Primer paso: con la contraseña correcta se pasa a pedir el código.
  Future<void> iniciarSesion({
    required String username,
    required String password,
  }) async {
    if (state.cargando) return;
    state = const LoginState(estado: EstadoLogin.cargando);

    final Result<SegundoFactor> resultado =
        await ref.read(iniciarSesionUseCaseProvider)(
      username: username,
      password: password,
    );

    if (resultado is Failure) {
      state = _estadoDeFallo(resultado);
      return;
    }
    state = LoginState(
      estado: EstadoLogin.codigo,
      segundoFactor: (resultado as Ok<SegundoFactor>).data,
    );
  }

  /// Segundo paso: con el código correcto empieza la sesión.
  Future<void> verificarCodigo(String codigo) async {
    final pendiente = state.segundoFactor;
    if (pendiente == null || state.verificando) return;
    state = LoginState(
      estado: EstadoLogin.verificando,
      segundoFactor: pendiente,
    );

    final Result<SesionUsuario> resultado = await ref
        .read(iniciarSesionUseCaseProvider)
        .verificar(desafio: pendiente.desafio, codigo: codigo);

    if (resultado is Failure) {
      final vencido = _detalle(resultado).motivo == 'DESAFIO_VENCIDO';
      state = LoginState(
        estado: vencido ? EstadoLogin.error : EstadoLogin.codigo,
        mensaje: mensajeCodigo(resultado),
        segundoFactor: vencido ? null : pendiente,
      );
      return;
    }
    final sesion = (resultado as Ok<SesionUsuario>).data;
    state = const LoginState(estado: EstadoLogin.exito);
    await ref.read(sessionControllerProvider.notifier).iniciarSesion(
          token: sesion.token,
          username: sesion.username,
          nombreCliente: sesion.nombreCliente,
          rol: sesion.rol,
        );
  }

  LoginState _estadoDeFallo(Failure fallo) {
    // Texto amigable por campo: el detalle que envía el backend nunca se
    // muestra en pantalla.
    final errores = <String, String>{};
    for (final campo in fallo.campos) {
      final nombre = campo.campo.toLowerCase();
      if (nombre.contains('user')) {
        errores['username'] = 'Revisa tu usuario.';
      } else if (nombre.contains('pass')) {
        errores['password'] = 'Revisa tu contraseña.';
      }
    }
    return LoginState(
      estado: EstadoLogin.error,
      mensaje: mensajeDeFallo(fallo, esLogin: true),
      erroresCampo: errores,
    );
  }
}
