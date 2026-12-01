import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gesto_pago_mobile/core/http/result.dart';
import 'package:gesto_pago_mobile/features/registro/data/registro_remote_datasource.dart';
import 'package:gesto_pago_mobile/features/registro/domain/calculo_identidad.dart';
import 'package:gesto_pago_mobile/features/registro/presentation/registro_screen.dart';

String _digito(String primeros17) => digitoVerificadorCurp(primeros17)!;

class _RegistroFalso implements RegistroRemoteDatasource {
  Map<String, Object?>? enviada;
  Result<CuentaCreada> respuesta = const Ok(
    CuentaCreada(
      nombreCompleto: 'Laura Garcia Lopez',
      username: 'laura.garcia',
      numeroCuenta: '846570860170',
      saldoInicial: 0,
    ),
    httpStatus: 201,
  );

  @override
  Future<Result<List<String>>> nacionalidades() async =>
      const Ok(['MEXICANA', 'CANADIENSE']);

  @override
  Future<Result<List<String>>> ocupaciones() async =>
      const Ok(['Contador', 'Contralor', 'Médico general']);

  @override
  Future<Result<List<RangoIngreso>>> rangosIngreso() async => const Ok([
        RangoIngreso(codigo: '10001_15000', etiqueta: r'$10,001 a $15,000'),
        RangoIngreso(codigo: '15001_25000', etiqueta: r'$15,001 a $25,000'),
      ]);

  final Set<String> correosRegistrados = {'ocupado@gmail.com'};

  @override
  Future<Result<bool>> correoDisponible(String correo) async =>
      Ok(!correosRegistrados.contains(correo), httpStatus: 200);

  final List<String> consultasCp = [];

  @override
  Future<Result<CodigoPostal>> codigoPostal(String cp) async {
    consultasCp.add(cp);
    if (cp == '99999') {
      return const Failure(
          tipo: TipoFallo.noEncontrado, mensaje: 'x', httpStatus: 404);
    }
    return const Ok(CodigoPostal(
      estado: 'Guanajuato',
      municipio: 'Dolores Hidalgo',
      colonias: ['Arboledas', 'Centro'],
    ));
  }

  @override
  Future<Result<CuentaCreada>> registrar(Map<String, Object?> solicitud) async {
    enviada = solicitud;
    return respuesta;
  }
}

Future<_RegistroFalso> _montar(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final falso = _RegistroFalso();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [registroDatasourceProvider.overrideWithValue(falso)],
      child: MaterialApp(home: RegistroScreen(hoy: DateTime(2026, 11, 27))),
    ),
  );
  await tester.pumpAndSettle();
  return falso;
}

Future<void> _escribir(WidgetTester tester, String campo, String texto) async {
  final f = find.byKey(ValueKey('registro-$campo'));
  await tester.ensureVisible(f);
  await tester.enterText(f, texto);
}

Future<void> _elegir(WidgetTester tester, String campo, String opcion) async {
  final f = find.byKey(ValueKey('registro-$campo'));
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

Future<void> _continuar(WidgetTester tester,
    [String boton = 'Continuar']) async {
  final f = find.widgetWithText(FilledButton, boton);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no avanza con datos vacíos y lo dice en cada campo',
      (tester) async {
    await _montar(tester);

    await _continuar(tester);

    expect(find.text('Paso 1 de 4  '), findsNothing);
    expect(find.text('Escribe tu nombre.'), findsOneWidget);
    expect(find.text('Este dato es obligatorio.'), findsNWidgets(2));
    expect(find.text('Indica tu fecha de nacimiento.'), findsOneWidget);
    expect(find.textContaining('para calcular tu CURP'), findsOneWidget);
    expect(find.textContaining('Tus datos'), findsOneWidget);
  });

  testWidgets('registro completo en 4 pasos: la cuenta nace en \$0.00',
      (tester) async {
    final falso = await _montar(tester);

    await _escribir(tester, 'nombre', 'Laura');
    await _escribir(tester, 'apellidoPaterno', 'Garcia');
    await _escribir(tester, 'apellidoMaterno', 'Lopez');
    // Fecha: el selector en modo texto
    await tester
        .ensureVisible(find.byKey(const ValueKey('registro-fechaNacimiento')));
    await tester.tap(find.byKey(const ValueKey('registro-fechaNacimiento')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '03/12/1995');
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    await _elegir(tester, 'sexo', 'Femenino');
    await _elegir(tester, 'estadoCivil', 'Soltero(a)');
    await _elegir(tester, 'estadoNacimiento', 'Guanajuato');
    // CURP y RFC se calculan: solo se escribe lo que los hace únicos
    // Por partes: iniciales, fecha, sexo, estado y letras internas
    for (final parte in ['M', 'GT', 'RPR']) {
      expect(find.text(parte), findsOneWidget);
    }
    // Iniciales y fecha se repiten en la CURP y en el RFC
    expect(find.text('GALL'), findsNWidgets(2));
    expect(find.text('950312'), findsNWidgets(2));
    await _escribir(tester, 'homoclaveCurp', '0');
    await _escribir(tester, 'homoclaveRfc', 'qa1');
    await _continuar(tester);

    expect(find.textContaining('Contacto y domicilio'), findsOneWidget);
    // Un correo con cuenta se avisa en vivo, sin llegar al final
    await _escribir(tester, 'correo', 'ocupado@gmail.com');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.textContaining('Este correo ya tiene una cuenta'), findsOneWidget);
    await _escribir(tester, 'correo', 'laura@example.com');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.textContaining('Este correo ya tiene una cuenta'), findsNothing);
    await _escribir(tester, 'telefono', '+52 1 418 123 9876');
    expect(find.text('418 123 9876'), findsOneWidget);
    // El código postal llena estado y municipio y habilita las colonias
    await _escribir(tester, 'codigoPostal', '37800');
    await tester.pumpAndSettle();
    expect(falso.consultasCp, ['37800']);
    expect(find.text('Guanajuato'), findsOneWidget);
    expect(find.text('Dolores Hidalgo'), findsOneWidget);
    final colonia = find.byWidgetPredicate((w) =>
        w.key is ValueKey &&
        '${(w.key! as ValueKey).value}'.startsWith('registro-colonia-'));
    await tester.ensureVisible(colonia);
    await tester.tap(colonia);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Centro').last);
    await tester.pumpAndSettle();
    await _escribir(tester, 'calle', 'Hidalgo');
    await _escribir(tester, 'numeroExterior', '12A-34');
    expect(find.text('1234'), findsOneWidget); // solo dígitos
    await _continuar(tester);

    await _escribir(tester, 'ocupacion', 'cont');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ocupacion-Contralor')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ocupacion-Contador')));
    await tester.pumpAndSettle();
    await _escribir(tester, 'empresa', 'Despacho');
    await _elegir(tester, 'rangoIngreso', r'$15,001 a $25,000');
    await _continuar(tester);

    // El usuario no se escribe: se asigna con el nombre
    expect(find.byKey(const ValueKey('registro-username')), findsNothing);
    expect(find.text('laura.garcia'), findsOneWidget);
    await _escribir(tester, 'password', 'Prueba#Ficticia9');
    await _escribir(tester, 'confirmacion', 'Prueba#Ficticia9');
    await _continuar(tester, 'Crear cuenta');

    final personales = falso.enviada!['datosPersonales']! as Map;
    expect(
        personales['curp'], 'GALL950312MGTRPR0${_digito('GALL950312MGTRPR0')}');
    expect(personales['rfc'], 'GALL950312QA1');
    expect(personales['fechaNacimiento'], '1995-03-12');
    expect(personales['sexo'], 'FEMENINO');
    expect(
        (falso.enviada!['datosContacto']! as Map)['telefonoMovil'], 4181239876);
    final laboral = falso.enviada!['informacionLaboral']! as Map;
    expect(laboral['ocupacion'], 'Contador');
    expect(laboral['rangoIngreso'], '15001_25000');
    final domicilio = falso.enviada!['domicilio']! as Map;
    expect(domicilio['colonia'], 'Centro');
    expect(domicilio['estado'], 'Guanajuato');
    expect(domicilio['municipio'], 'Dolores Hidalgo');
    expect((falso.enviada!['loginCredenciales']! as Map).containsKey('username'),
        isFalse);
    expect(domicilio['numeroExterior'], '1234');
    expect((falso.enviada!['loginCredenciales']! as Map).containsKey('pin'),
        isFalse);
    expect(find.text('Tu cuenta está lista'), findsOneWidget);
    expect(find.text('846570860170'), findsOneWidget);
    expect(find.textContaining('\$0.00'), findsWidgets);
  });

  testWidgets(
      'sin completar el formulario no envía nada ni muestra texto del servidor',
      (tester) async {
    final falso = await _montar(tester);
    falso.respuesta = const Failure(
      tipo: TipoFallo.desconocido,
      mensaje: 'texto técnico del servidor',
      httpStatus: 409,
    );
    // Sin completar el formulario no se envía nada
    await _continuar(tester);
    expect(falso.enviada, isNull);
    expect(find.text('texto técnico del servidor'), findsNothing);
  });

  testWidgets('cada nombre es una palabra: los espacios no se pueden escribir',
      (tester) async {
    await _montar(tester);
    await _escribir(tester, 'nombre', 'Juan Carlos');
    await tester.pump();
    final campo = tester.widget<TextField>(find.descendant(
        of: find.byKey(const ValueKey('registro-nombre')),
        matching: find.byType(TextField)));
    expect(campo.controller!.text, 'JuanCarlos');
  });

  testWidgets('los errores aparecen en vivo, al escribir', (tester) async {
    await _montar(tester);
    await _escribir(tester, 'apellidoPaterno', 'Li');
    await tester.pump();
    expect(find.textContaining('Usa de 3 a 60 letras'), findsOneWidget);
  });
}
