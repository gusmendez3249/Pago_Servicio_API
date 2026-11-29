import '../../../../core/http/api_client.dart';
import '../../../../core/http/result.dart';
import '../models/login_request_model.dart';
import '../../domain/entities/segundo_factor.dart';
import '../models/login_response_model.dart';
import '../models/segundo_factor_model.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._api);

  final ApiClient _api;

  /// Primer paso: usuario y contraseña. Devuelve el desafío del segundo factor.
  Future<Result<SegundoFactor>> login(LoginRequestModel peticion) {
    return _api.post<SegundoFactor>(
      '/api/v1/auth/login',
      body: peticion.toJson(),
      autenticada: false,
      parser: (data) => SegundoFactorModel.fromLoginJson(
          Map<String, dynamic>.from(data as Map)),
    );
  }

  /// Segundo paso: desafío + código de la app autenticadora. Devuelve la sesión.
  Future<Result<LoginResponseModel>> verificar({
    required String desafio,
    required String codigo,
  }) {
    return _api.post<LoginResponseModel>(
      '/api/v1/auth/login/verificar',
      body: {'desafio': desafio, 'codigo': codigo},
      autenticada: false,
      parser: (data) =>
          LoginResponseModel.fromJson(Map<String, dynamic>.from(data as Map)),
    );
  }

  Future<Result<void>> logout() {
    return _api.post<void>('/api/v1/auth/logout', parser: (_) {});
  }
}
