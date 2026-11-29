import '../../../../core/http/result.dart';
import '../entities/segundo_factor.dart';
import '../entities/sesion_usuario.dart';

abstract interface class AuthRepository {
  /// Primer paso: valida la contraseña y devuelve el desafío del segundo factor.
  Future<Result<SegundoFactor>> iniciarSesion({
    required String username,
    required String password,
  });

  /// Segundo paso: con el código correcto devuelve la sesión.
  Future<Result<SesionUsuario>> verificarCodigo({
    required String desafio,
    required String codigo,
  });

  /// Un 401 (token ya vencido) se considera éxito.
  Future<Result<void>> cerrarSesion();
}
