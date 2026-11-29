import 'package:flutter_test/flutter_test.dart';
import 'package:gesto_pago_mobile/features/registro/domain/calculo_identidad.dart';

DatosIdentidad _persona({
  String nombre = 'Laura',
  String? segundo,
  String paterno = 'Garcia',
  String materno = 'Lopez',
  DateTime? nacimiento,
  String sexo = 'FEMENINO',
  String entidad = 'GT',
}) =>
    DatosIdentidad(
      nombre: nombre,
      segundoNombre: segundo,
      apellidoPaterno: paterno,
      apellidoMaterno: materno,
      nacimiento: nacimiento ?? DateTime(1995, 3, 12),
      sexo: sexo,
      entidad: entidad,
    );

void main() {
  test(
      'CURP públicas conocidas: cálculo y dígito verificador (igual que la web)',
      () {
    final amlo = _persona(
      nombre: 'Andrés',
      segundo: 'Manuel',
      paterno: 'López',
      materno: 'Obrador',
      nacimiento: DateTime(1953, 11, 13),
      sexo: 'MASCULINO',
      entidad: 'TC',
    );
    expect(prefijoCurp(amlo), 'LOOA531113HTCPBN');
    expect(curpCompleta(amlo, '0'), 'LOOA531113HTCPBN07');
    expect(prefijoRfc(amlo), 'LOOA531113');

    final epn = _persona(
      nombre: 'Enrique',
      paterno: 'Peña',
      materno: 'Nieto',
      nacimiento: DateTime(1966, 7, 20),
      sexo: 'MASCULINO',
      entidad: 'MC',
    );
    expect(prefijoCurp(epn), 'PXNE660720HMCXTN');
    expect(curpCompleta(epn, '0'), 'PXNE660720HMCXTN06');
    expect(prefijoRfc(epn), 'PENX660720');
  });

  test('María con segundo nombre, partículas y Ñ inicial', () {
    expect(
        prefijoCurp(_persona(nombre: 'María', segundo: 'Fernanda'))!
            .substring(0, 4),
        'GALF');
    expect(
        prefijoCurp(_persona(paterno: 'De la Cruz'))!.substring(0, 4), 'CULL');
    expect(prefijoCurp(_persona(paterno: 'Ñuñez'))!.substring(0, 4), 'XULL');
    expect(prefijoRfc(_persona(paterno: 'Ek')), 'ELLA950312');
  });

  test('sin datos o con sexo Otro no hay CURP; diferenciador por año', () {
    expect(prefijoCurp(_persona(sexo: 'OTRO')), isNull);
    expect(prefijoCurp(_persona(entidad: '')), isNull);
    expect(diferenciadorValido('0', DateTime(1995)), isTrue);
    expect(diferenciadorValido('A', DateTime(1995)), isFalse);
    expect(diferenciadorValido('A', DateTime(2004)), isTrue);
    expect(curpCompleta(_persona(), 'A'), isNull);
    expect(normalizar(' Ángel  Güemes Ñandú '), 'ANGEL GUEMES ÑANDU');
  });
}
