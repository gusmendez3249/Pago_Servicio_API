import 'dart:typed_data';

/// Datos para dar de alta la app autenticadora (solo la primera vez).
class AltaAutenticador {
  const AltaAutenticador({
    required this.qrPng,
    required this.secreto,
    required this.uriAlta,
  });

  /// QR en PNG listo para `Image.memory`.
  final Uint8List qrPng;

  /// Clave para escribirla a mano si no se puede escanear.
  final String secreto;

  /// `otpauth://` (abre la app autenticadora en el teléfono).
  final String uriAlta;
}

/// Segundo paso del inicio de sesión: la contraseña fue correcta y falta el
/// código de 6 dígitos de la app autenticadora.
class SegundoFactor {
  const SegundoFactor({
    required this.desafio,
    required this.expiraEnSegundos,
    this.alta,
  });

  final String desafio;
  final int expiraEnSegundos;

  /// Presente solo si el usuario aún no tiene app autenticadora.
  final AltaAutenticador? alta;
}
