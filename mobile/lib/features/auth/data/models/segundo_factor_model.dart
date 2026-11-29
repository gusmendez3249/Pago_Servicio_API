import 'dart:convert';

import '../../../../core/http/json_helpers.dart';
import '../../domain/entities/segundo_factor.dart';

/// `data.segundoFactor` de `POST /api/v1/auth/login`.
class SegundoFactorModel {
  /// Lanza [FormatException] si falta el desafío (el ApiClient lo convierte en fallo).
  static SegundoFactor fromLoginJson(Map<String, dynamic> json) {
    final f = json['segundoFactor'];
    if (f is! Map) {
      throw const FormatException(
          'La respuesta de login no incluye el segundo factor.');
    }
    final mapa = Map<String, dynamic>.from(f);
    final desafio = aString(mapa['desafio']);
    if (desafio == null || desafio.isEmpty) {
      throw const FormatException(
          'La respuesta de login no incluye el desafío.');
    }
    return SegundoFactor(
      desafio: desafio,
      expiraEnSegundos: aInt(mapa['expiraEnSegundos']) ?? 300,
      alta: _alta(mapa),
    );
  }

  static AltaAutenticador? _alta(Map<String, dynamic> f) {
    if (aString(f['tipo']) != 'ALTA_AUTENTICADOR') return null;
    final qr = aString(f['qr']);
    final secreto = aString(f['secreto']);
    final uri = aString(f['uriAlta']);
    if (qr == null || secreto == null || uri == null) return null;
    final coma = qr.indexOf(',');
    return AltaAutenticador(
      qrPng: base64Decode(coma >= 0 ? qr.substring(coma + 1) : qr),
      secreto: secreto,
      uriAlta: uri,
    );
  }
}
