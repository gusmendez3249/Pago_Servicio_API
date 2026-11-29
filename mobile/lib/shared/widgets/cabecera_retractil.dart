import 'package:flutter/material.dart';

/// Aviso global para subir al inicio del contenido de la pantalla visible
/// (al tocar en la barra inferior la sección en la que ya se está).
class AvisoSubirAlInicio extends ChangeNotifier {
  void avisar() => notifyListeners();
}

final AvisoSubirAlInicio avisoSubirAlInicio = AvisoSubirAlInicio();

/// Lleva cuánto se ha bajado en el contenido de la pantalla para encoger la
/// cabecera, y sube al inicio cuando se pide con [avisoSubirAlInicio].
class ControlRetractil extends StatefulWidget {
  const ControlRetractil({super.key, required this.child});

  final Widget child;

  @override
  State<ControlRetractil> createState() => _ControlRetractilState();
}

class _ControlRetractilState extends State<ControlRetractil> {
  final ValueNotifier<double> _desplazamiento = ValueNotifier(0);
  ScrollPosition? _posicion;

  @override
  void initState() {
    super.initState();
    avisoSubirAlInicio.addListener(_subir);
  }

  @override
  void dispose() {
    avisoSubirAlInicio.removeListener(_subir);
    _desplazamiento.dispose();
    super.dispose();
  }

  void _subir() {
    final p = _posicion;
    if (p == null || !p.hasPixels || p.pixels <= p.minScrollExtent) return;
    final reducir = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reducir) {
      p.jumpTo(p.minScrollExtent);
    } else {
      p.animateTo(
        p.minScrollExtent,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool _alDesplazar(ScrollNotification n) {
    // Solo la lista principal (no las filas horizontales ni listas anidadas)
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    _posicion = Scrollable.maybeOf(n.context!)?.position ?? _posicion;
    final pixeles = n.metrics.pixels - n.metrics.minScrollExtent;
    _desplazamiento.value = pixeles < 0 ? 0 : pixeles;
    return false;
  }

  @override
  Widget build(BuildContext context) => _AlcanceRetractil(
        estado: this,
        notifier: _desplazamiento,
        child: widget.child,
      );
}

class _AlcanceRetractil extends InheritedNotifier<ValueNotifier<double>> {
  const _AlcanceRetractil({
    required this.estado,
    required super.notifier,
    required super.child,
  });

  final _ControlRetractilState estado;

  static _AlcanceRetractil? de(BuildContext context, {bool escuchar = true}) =>
      escuchar
          ? context.dependOnInheritedWidgetOfExactType<_AlcanceRetractil>()
          : context.getInheritedWidgetOfExactType<_AlcanceRetractil>();
}

/// Envuelve el contenido desplazable para informar cuánto se ha bajado.
class EscuchaDesplazamiento extends StatelessWidget {
  const EscuchaDesplazamiento({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final alcance = _AlcanceRetractil.de(context, escuchar: false);
    if (alcance == null) return child;
    return NotificationListener<ScrollNotification>(
      onNotification: alcance.estado._alDesplazar,
      child: child,
    );
  }
}

/// Cabecera que se encoge (y se desvanece) mientras se baja en el contenido:
/// al bajar su propia altura desaparece por completo; al volver arriba
/// reaparece.
class CabeceraRetractil extends StatefulWidget {
  const CabeceraRetractil({
    super.key,
    required this.activa,
    required this.child,
  });

  final bool activa;
  final Widget child;

  @override
  State<CabeceraRetractil> createState() => _CabeceraRetractilState();
}

class _CabeceraRetractilState extends State<CabeceraRetractil> {
  final GlobalKey _clave = GlobalKey();
  double _alto = 0;

  void _medir() {
    final alto = _clave.currentContext?.size?.height ?? 0;
    if (alto > 0 && alto != _alto && mounted) setState(() => _alto = alto);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.activa) return widget.child;
    final bajado = _AlcanceRetractil.de(context)?.notifier?.value ?? 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _medir());
    final visible = _alto <= 0 ? 1.0 : (1 - bajado / _alto).clamp(0.0, 1.0);
    return ClipRect(
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: visible,
        child: Opacity(
          opacity: Curves.easeIn.transform(visible),
          child: KeyedSubtree(key: _clave, child: widget.child),
        ),
      ),
    );
  }
}
