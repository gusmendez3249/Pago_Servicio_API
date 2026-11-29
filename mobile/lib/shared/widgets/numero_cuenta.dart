import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/config/app_theme.dart';

/// Número de cuenta en grupos de 4 ("7202 6943 8052").
String agruparCuenta(String numero) => numero
    .replaceAll(RegExp(r'\s+'), '')
    .replaceAllMapped(RegExp(r'.{4}(?=.)'), (m) => '${m.group(0)} ');

/// Cuánto tiempo queda visible el número completo antes de ocultarse solo.
const Duration visibleCuenta = Duration(seconds: 30);

/// Número de cuenta enmascarado por omisión, igual que la web: el ojo lo
/// muestra completo (y aparece "copiar"); se vuelve a ocultar solo a los 30
/// segundos o al tocar el ojo otra vez. Toma el color del texto donde está
/// (blanco en la franja, negro en la hoja).
class NumeroCuenta extends StatefulWidget {
  const NumeroCuenta({
    super.key,
    required this.numero,
    required this.enmascarado,
    this.prefijo = 'Cuenta',
    this.estilo,
    this.conCopiar = true,
  });

  /// Muestra el botón "copiar" cuando el número está visible. En la franja del
  /// inicio no cabe junto al saldo: ahí solo va el ojo.
  final bool conCopiar;

  final String numero;
  final String enmascarado;
  final String prefijo;
  final TextStyle? estilo;

  @override
  State<NumeroCuenta> createState() => _NumeroCuentaState();
}

class _NumeroCuentaState extends State<NumeroCuenta> {
  bool _visible = false;
  bool _copiado = false;
  Timer? _temporizador;

  @override
  void dispose() {
    _temporizador?.cancel();
    super.dispose();
  }

  void _alternar() {
    _temporizador?.cancel();
    setState(() {
      _visible = !_visible;
      _copiado = false;
    });
    if (_visible) {
      _temporizador = Timer(visibleCuenta, () {
        if (mounted) setState(() => _visible = false);
      });
    }
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: widget.numero));
    if (mounted) setState(() => _copiado = true);
  }

  @override
  Widget build(BuildContext context) {
    final estilo = (widget.estilo ?? DefaultTextStyle.of(context).style)
        .copyWith(fontFeatures: kCifras);
    final color = estilo.color;
    Widget boton(IconData icono, String etiqueta, VoidCallback alTocar,
            {Key? key}) =>
        IconButton(
          key: key,
          onPressed: alTocar,
          tooltip: etiqueta,
          icon: Icon(icono, size: 20, color: color),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          padding: EdgeInsets.zero,
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Semantics(
            liveRegion: true,
            // Si no cabe, se reduce un poco en lugar de cortarse
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${widget.prefijo} ${_visible ? agruparCuenta(widget.numero) : widget.enmascarado}',
                key: const ValueKey('numero-cuenta'),
                maxLines: 1,
                style: estilo,
              ),
            ),
          ),
        ),
        boton(
          _visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          _visible
              ? 'Ocultar número de cuenta'
              : 'Mostrar número de cuenta completo',
          _alternar,
          key: const ValueKey('numero-cuenta-ver'),
        ),
        if (_visible && widget.conCopiar)
          boton(
            _copiado ? Icons.check : Icons.copy_rounded,
            _copiado ? 'Número copiado' : 'Copiar número de cuenta',
            _copiar,
          ),
      ],
    );
  }
}
