import 'package:flutter_test/flutter_test.dart';
import 'package:gesto_pago_mobile/features/registro/domain/reglas_registro.dart';

void main() {
  test('dígito verificador de la CURP', () {
    expect(digitoCurpValido('PERJ950515HDFRMN06'), isTrue);
    expect(digitoCurpValido('PERJ950515HDFRMN01'), isFalse);
  });

  test('la CURP debe coincidir con fecha y sexo', () {
    final f = DateTime(1995, 5, 15);
    expect(errorCurp('PERJ950515HDFRMN06', f, 'MASCULINO'), isNull);
    expect(errorCurp('PERJ950515HDFRMN06', DateTime(1985, 5, 15), 'MASCULINO'),
        ErrorCurp.fecha);
    expect(errorCurp('PERJ950515HDFRMN06', f, 'FEMENINO'), ErrorCurp.sexo);
    expect(errorCurp('perj', f, 'MASCULINO'), ErrorCurp.formato);
  });

  test('el RFC corresponde a la CURP y no es genérico', () {
    expect(errorRfc('PERJ9505151A2', 'PERJ950515HDFRMN06'), isNull);
    expect(errorRfc('XAXX950515AB1', 'PERJ950515HDFRMN06'), ErrorRfc.generico);
    expect(errorRfc('LOPJ8505151A2', 'PERJ950515HDFRMN06'), ErrorRfc.curp);
  });

  test('edad, contraseña, nombres y apellidos', () {
    final hoy = DateTime(2026, 11, 27);
    expect(edad(DateTime(2008, 11, 27), hoy), 18);
    expect(edad(DateTime(2008, 11, 28), hoy), 17);
    expect(passwordValida('Password123!'), isTrue);
    expect(passwordValida('password123'), isFalse);
    expect(passwordValida('Pass word1!'), isFalse);
    expect(nombreSimpleValido('Li'), isTrue);
    expect(nombreSimpleValido('L'), isFalse);
    expect(nombreSimpleValido('Ana María'), isFalse,
        reason: 'un nombre por campo');
    expect(nombreSimpleValido('A' * 62), isTrue);
    expect(nombreSimpleValido('A' * 63), isFalse);
    expect(apellidoValido('De la Cruz'), isTrue);
    expect(apellidoValido('Li'), isFalse);
    expect(apellidoValido('A' * 60), isTrue);
    expect(apellidoValido('A' * 61), isFalse);
  });

  test('correo con formato estricto', () {
    for (final valido in ['ana@gmail.com', 'ana.lopez+banco@correo.com.mx']) {
      expect(patronCorreo.hasMatch(valido), isTrue, reason: valido);
    }
    for (final invalido in [
      'ana@gmail',
      'ana..lopez@gmail.com',
      '.ana@gmail.com',
      'ana.@gmail.com',
      'ana@-gmail.com',
      'ana@gmail.c',
      'ana@gmail.c0m',
      'ana@@gmail.com',
    ]) {
      expect(patronCorreo.hasMatch(invalido), isFalse, reason: invalido);
    }
  });

  test('usuarioBase: nombre.apellido sin acentos ni ñ, igual que el backend', () {
    expect(usuarioBase('Laura', 'García'), 'laura.garcia');
    expect(usuarioBase('Inés', 'De la Cruz'), 'ines.delacruz');
    expect(usuarioBase('Ñuria', 'Núñez'), 'nuria.nunez');
    expect(usuarioBase('Maximilianoalejandroo', 'Hernandezgutierrezlopez'),
        'maximilianoalejandro.hernandezgutierrezlo');
    expect(usuarioBase('', 'García'), '');
  });
}
