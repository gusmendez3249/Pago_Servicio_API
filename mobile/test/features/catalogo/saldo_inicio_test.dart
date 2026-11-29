import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gesto_pago_mobile/core/http/result.dart';
import 'package:gesto_pago_mobile/features/catalogo/presentation/widgets/saldo_inicio.dart';
import 'package:gesto_pago_mobile/features/cuenta/presentation/providers/cuenta_providers.dart';
import 'package:gesto_pago_mobile/features/pago/domain/entities/cuenta_cliente.dart';

Future<void> _montar(WidgetTester tester, Result<List<CuentaCliente>> r) async {
  await tester.pumpWidget(ProviderScope(
    overrides: [cuentasClienteProvider.overrideWith((ref) async => r)],
    child: const MaterialApp(
        home: Scaffold(body: SaldoInicio(saludo: 'Hola, Laura'))),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra el saldo disponible y la cuenta enmascarada', (tester) async {
    await _montar(
        tester,
        const Ok([
          CuentaCliente(
              numCuenta: '720269438052',
              numCuentaEnmascarada: '********8052',
              saldo: 1250.5),
        ]));
    expect(find.text('Saldo disponible'), findsOneWidget);
    expect(find.textContaining('1,250.50'), findsOneWidget);
    expect(find.text('Cuenta ********8052'), findsOneWidget);
    expect(find.textContaining('720269438052'), findsNothing);
    expect(find.text('Hola, Laura'), findsOneWidget);
  });

  testWidgets('con varias cuentas suma el saldo', (tester) async {
    await _montar(
        tester,
        const Ok([
          CuentaCliente(numCuenta: '1', numCuentaEnmascarada: '****1', saldo: 100),
          CuentaCliente(numCuenta: '2', numCuentaEnmascarada: '****2', saldo: 50.25),
        ]));
    expect(find.textContaining('150.25'), findsOneWidget);
    expect(find.text('En 2 cuentas'), findsOneWidget);
  });

  testWidgets('si falla lo dice amable y deja reintentar', (tester) async {
    await _montar(tester,
        const Failure(tipo: TipoFallo.red, mensaje: 'x', httpStatus: 0));
    expect(find.text('No pudimos cargar tu saldo.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.text('x'), findsNothing);
  });
}
