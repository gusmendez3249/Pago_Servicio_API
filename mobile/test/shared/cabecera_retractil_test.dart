import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gesto_pago_mobile/shared/widgets/app_scaffold.dart';
import 'package:gesto_pago_mobile/shared/widgets/cabecera_retractil.dart';

Widget _pantalla({required bool retractil}) => MaterialApp(
      home: Scaffold(
        body: MarcoBanda(
          marca: true,
          cabeceraRetractil: retractil,
          cabecera: const SizedBox(
              height: 200, child: Text('Saldo', key: ValueKey('cabecera'))),
          cuerpo: ListView.builder(
            itemCount: 60,
            itemBuilder: (_, i) => SizedBox(height: 60, child: Text('Fila $i')),
          ),
        ),
      ),
    );

double _altoVisible(WidgetTester tester) =>
    tester.getSize(find.byType(CabeceraRetractil)).height;

void main() {
  testWidgets('la cabecera se encoge al bajar y reaparece al subir',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_pantalla(retractil: true));
    await tester.pump();
    final completo = _altoVisible(tester);
    expect(completo, greaterThan(200));

    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pump();
    expect(_altoVisible(tester), lessThan(completo));
    expect(_altoVisible(tester), greaterThan(0));

    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(_altoVisible(tester), 0);
    // La barra con el logotipo sigue visible
    expect(find.byType(BarraSuperior), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(_altoVisible(tester), completo);
  });

  testWidgets('sin retráctil la cabecera no cambia', (tester) async {
    await tester.pumpWidget(_pantalla(retractil: false));
    await tester.pump();
    final antes = tester.getSize(find.byKey(const ValueKey('cabecera'))).height;
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cabecera')).hitTestable(), findsOneWidget);
    expect(tester.getSize(find.byKey(const ValueKey('cabecera'))).height, antes);
  });

  testWidgets('el aviso de subir lleva el contenido al inicio', (tester) async {
    await tester.pumpWidget(_pantalla(retractil: true));
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('Fila 0'), findsNothing);

    avisoSubirAlInicio.avisar();
    await tester.pumpAndSettle();
    expect(find.text('Fila 0'), findsOneWidget);
  });
}
