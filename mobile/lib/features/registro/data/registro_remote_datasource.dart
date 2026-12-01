import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/http/api_client.dart';
import '../../../core/http/api_providers.dart';
import '../../../core/http/json_helpers.dart';
import '../../../core/http/result.dart';

/// Cuenta recién creada (respuesta del registro).
class CuentaCreada {
  const CuentaCreada({
    required this.nombreCompleto,
    required this.username,
    required this.numeroCuenta,
    required this.saldoInicial,
  });

  final String nombreCompleto;
  final String username;
  final String numeroCuenta;
  final double saldoInicial;
}

/// Registro público de clientes (bandera 1) y catálogo de nacionalidades.
/// Estado, municipio y colonias de un código postal (catálogo SEPOMEX).
class CodigoPostal {
  const CodigoPostal({
    required this.estado,
    required this.municipio,
    required this.colonias,
  });

  final String estado;
  final String municipio;
  final List<String> colonias;
}

/// Rango de ingreso mensual del catálogo.
class RangoIngreso {
  const RangoIngreso({required this.codigo, required this.etiqueta});

  final String codigo;
  final String etiqueta;
}

/// Los catálogos se piden al abrir el registro, que puede ser justo cuando el
/// servidor (plan gratuito de Render) despierta: tarda hasta un minuto.
const Duration esperaCatalogo = Duration(seconds: 70);

class RegistroRemoteDatasource {
  RegistroRemoteDatasource(this._api);

  final ApiClient _api;

  Future<Result<List<String>>> nacionalidades() {
    return _api.get<List<String>>(
      '/api/v1/cat/nacionalidades',
      autenticada: false,
      receiveTimeout: esperaCatalogo,
      parser: (data) => [
        if (data is List)
          for (final n in data)
            if (n is Map && aString(n['nombre']) != null) aString(n['nombre'])!,
      ],
    );
  }

  Future<Result<List<String>>> ocupaciones() {
    return _api.get<List<String>>(
      '/api/v1/cat/ocupaciones',
      autenticada: false,
      receiveTimeout: esperaCatalogo,
      parser: (data) => [
        if (data is List)
          for (final o in data)
            if (o is String && o.isNotEmpty) o,
      ],
    );
  }

  Future<Result<List<RangoIngreso>>> rangosIngreso() {
    return _api.get<List<RangoIngreso>>(
      '/api/v1/cat/rangos-ingreso',
      autenticada: false,
      receiveTimeout: esperaCatalogo,
      parser: (data) => [
        if (data is List)
          for (final r in data)
            if (r is Map &&
                aString(r['codigo']) != null &&
                aString(r['etiqueta']) != null)
              RangoIngreso(
                  codigo: aString(r['codigo'])!,
                  etiqueta: aString(r['etiqueta'])!),
      ],
    );
  }

  /// ¿El correo está libre? Por POST para que no quede en la URL; el
  /// servidor tiene límite por IP.
  Future<Result<bool>> correoDisponible(String correo) {
    return _api.post<bool>(
      '/api/v1/registro/correo-disponible',
      body: {'correo': correo},
      autenticada: false,
      parser: (data) => data is Map && data['disponible'] == true,
    );
  }

  Future<Result<CodigoPostal>> codigoPostal(String cp) {
    return _api.get<CodigoPostal>(
      '/api/v1/cp/$cp',
      autenticada: false,
      parser: (data) {
        final m = data is Map ? data : const {};
        final colonias = m['colonias'];
        return CodigoPostal(
          estado: aString(m['estado']) ?? '',
          municipio: aString(m['municipio']) ?? '',
          colonias: [
            if (colonias is List)
              for (final c in colonias)
                if (c is String && c.isNotEmpty) c,
          ],
        );
      },
    );
  }

  Future<Result<CuentaCreada>> registrar(Map<String, Object?> solicitud) {
    return _api.post<CuentaCreada>(
      '/api/v1/layaway/cliente',
      body: solicitud,
      autenticada: false,
      receiveTimeout: const Duration(seconds: 30),
      parser: (data) {
        final m = data is Map ? data : const {};
        return CuentaCreada(
          nombreCompleto: aString(m['nombreCompleto']) ?? '',
          username: aString(m['username']) ?? '',
          numeroCuenta: aString(m['numeroCuenta']) ?? '',
          saldoInicial: aDouble(m['saldoInicial']) ?? 0,
        );
      },
    );
  }
}

final registroDatasourceProvider = Provider<RegistroRemoteDatasource>(
  (ref) => RegistroRemoteDatasource(ref.watch(apiClientProvider)),
);
