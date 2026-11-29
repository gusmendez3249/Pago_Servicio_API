import '../../../../core/http/result.dart';
import '../entities/segundo_factor.dart';
import '../entities/sesion_usuario.dart';
import '../repositories/auth_repository.dart';

class IniciarSesionUseCase {
  const IniciarSesionUseCase(this._repositorio);

  final AuthRepository _repositorio;

  /// Primer paso: la sesión todavía no empieza.
  Future<Result<SegundoFactor>> call({
    required String username,
    required String password,
  }) {
    return _repositorio.iniciarSesion(username: username, password: password);
  }

  /// Segundo paso: código de la app autenticadora.
  Future<Result<SesionUsuario>> verificar({
    required String desafio,
    required String codigo,
  }) {
    return _repositorio.verificarCodigo(desafio: desafio, codigo: codigo);
  }
}
