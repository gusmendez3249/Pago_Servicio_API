import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gesto_pago_mobile/shared/widgets/numero_cuenta.dart';

void main() {
  test('agrupa de 4 en 4', () {
    expect(agruparCuenta('720269438052'), '7202 6943 8052');
  });

  testWidgets('oculto por omisión, el ojo lo muestra y se oculta a los 30 s',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: NumeroCuenta(numero: '720269438052', enmascarado: '********8052'),
      ),
    ));
    expect(find.text('Cuenta ********8052'), findsOneWidget);
    expect(find.textContaining('7202'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('numero-cuenta-ver')));
    await tester.pump();
    expect(find.text('Cuenta 7202 6943 8052'), findsOneWidget);
    expect(find.byTooltip('Copiar número de cuenta'), findsOneWidget);

    await tester.pump(visibleCuenta);
    expect(find.text('Cuenta ********8052'), findsOneWidget);
  });
}
