import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/http/result.dart';
import '../../../../shared/widgets/numero_cuenta.dart';
import '../../../cuenta/presentation/providers/cuenta_providers.dart';
import '../../../pago/domain/entities/cuenta_cliente.dart';
import '../../domain/utils/formato_catalogo.dart';

/// Primera fila de la franja del inicio, igual que la web: a la izquierda el
/// saludo y la cuenta; a la derecha el saldo disponible (el de su cuenta o la
/// suma si tiene varias). Va sobre negro y ocupa una sola fila para que la
/// franja no pase de media pantalla.
class SaldoInicio extends ConsumerWidget {
  const SaldoInicio({super.key, required this.saludo});

  final String saludo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colores = ColoresApp.de(context);
    final cuentas = ref.watch(cuentasClienteProvider);
    final secundario =
        estiloTexto(tamano: Escala.s13, color: colores.textoSecundario);

    final datos = switch (cuentas) {
      AsyncData(value: Ok<List<CuentaCliente>>(:final data)) => data,
      _ => null,
    };
    final cuenta = datos == null
        ? null
        : datos.isEmpty
            ? 'Aún no tienes cuentas activas'
            : datos.length == 1
                ? 'Cuenta ${datos.first.numCuentaEnmascarada}'
                : 'En ${datos.length} cuentas';

    final Widget saldo = switch (cuentas) {
      AsyncData(value: Ok<List<CuentaCliente>>(:final data)) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            formatearMoneda(data.fold<double>(0, (s, c) => s + c.saldo)),
            key: const ValueKey('inicio-saldo'),
            style: estiloImporte(tamano: Escala.s28, color: colores.texto),
          ),
        ),
      AsyncLoading() => Semantics(
          label: 'Cargando tu saldo',
          child: Container(
            width: 120,
            height: 30,
            decoration: BoxDecoration(
              color: colores.linea,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      _ => Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('No pudimos cargar tu saldo.',
                textAlign: TextAlign.right, style: secundario),
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, Medidas.tactil),
              ),
              onPressed: () => ref.invalidate(cuentasClienteProvider),
              child: const Text('Reintentar'),
            ),
          ],
        ),
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  saludo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: estiloTitular(
                      tamano: Escala.s20 + 2, color: colores.texto),
                ),
              ),
              if (datos != null && datos.length == 1)
                NumeroCuenta(
                  numero: datos.first.numCuenta,
                  enmascarado: datos.first.numCuentaEnmascarada,
                  estilo: secundario,
                  conCopiar: false,
                )
              else if (cuenta != null) ...[
                const SizedBox(height: Esp.x1),
                Text(cuenta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: secundario),
              ],
            ],
          ),
        ),
        const SizedBox(width: Esp.x3),
        Flexible(
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('Saldo disponible', style: secundario),
                const SizedBox(height: 2),
                saldo,
              ],
            ),
          ),
        ),
      ],
    );
  }
}
