import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../core/http/result.dart';
import '../../../cuenta/presentation/providers/cuenta_providers.dart';
import '../../../pago/domain/entities/cuenta_cliente.dart';
import '../../domain/utils/formato_catalogo.dart';

/// Saldo disponible en la franja del inicio, igual que la web: el de su
/// cuenta o la suma si tiene varias. Va sobre negro.
class SaldoInicio extends ConsumerWidget {
  const SaldoInicio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colores = ColoresApp.de(context);
    final cuentas = ref.watch(cuentasClienteProvider);
    final etiqueta = estiloTexto(tamano: Escala.s14, color: colores.textoSecundario);

    final Widget contenido = switch (cuentas) {
      AsyncData(value: Ok<List<CuentaCliente>>(:final data)) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              formatearMoneda(data.fold<double>(0, (s, c) => s + c.saldo)),
              key: const ValueKey('inicio-saldo'),
              style: estiloImporte(tamano: Escala.s40, color: colores.texto),
            ),
            const SizedBox(height: Esp.x1),
            Text(
              data.isEmpty
                  ? 'Aún no tienes cuentas activas'
                  : data.length == 1
                      ? 'Cuenta ${data.first.numCuentaEnmascarada}'
                      : 'En ${data.length} cuentas',
              style: etiqueta,
            ),
          ],
        ),
      AsyncLoading() => Semantics(
          label: 'Cargando tu saldo',
          child: Container(
            width: 160,
            height: 40,
            decoration: BoxDecoration(
              color: colores.linea,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
      _ => Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Esp.x2,
          children: [
            Text('No pudimos cargar tu saldo.',
                style: estiloTexto(tamano: Escala.s16, color: colores.textoSecundario)),
            TextButton(
              onPressed: () => ref.invalidate(cuentasClienteProvider),
              child: const Text('Reintentar'),
            ),
          ],
        ),
    };

    return Semantics(
      container: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Saldo disponible', style: etiqueta),
          const SizedBox(height: Esp.x1),
          contenido,
        ],
      ),
    );
  }
}
