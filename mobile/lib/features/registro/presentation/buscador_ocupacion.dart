import 'package:flutter/material.dart';

import '../../../core/config/app_theme.dart';
import '../../../shared/entrada/entrada.dart';

/// Sin acentos, en minúsculas y con espacios simples: así «medico» encuentra
/// «Médico».
String claveBusqueda(String texto) {
  const acentos = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
  final buffer = StringBuffer();
  for (final c in texto.toLowerCase().split('')) {
    buffer.write(acentos[c] ?? c);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Opciones que contienen lo escrito; primero las que empiezan con ello.
List<String> filtrarCatalogo(List<String> opciones, String texto,
    {int maximo = 8}) {
  final q = claveBusqueda(texto);
  if (q.isEmpty) return opciones.take(maximo).toList();
  final empiezan = <String>[];
  final contienen = <String>[];
  for (final o in opciones) {
    final k = claveBusqueda(o);
    if (k.startsWith(q)) {
      empiezan.add(o);
    } else if (k.contains(q)) {
      contienen.add(o);
    }
  }
  return [...empiezan, ...contienen].take(maximo).toList();
}

/// La opción del catálogo que coincide con el texto (sin importar acentos ni
/// mayúsculas), o null.
String? opcionDelCatalogo(List<String> opciones, String texto) {
  final q = claveBusqueda(texto);
  if (q.isEmpty) return null;
  for (final o in opciones) {
    if (claveBusqueda(o) == q) return o;
  }
  return null;
}

/// Ocupación: se busca letra por letra y solo acepta valores del catálogo.
/// Al salir del campo, un texto que coincide se cambia por la opción tal
/// como está en el catálogo.
class BuscadorOcupacion extends StatefulWidget {
  const BuscadorOcupacion({
    super.key,
    required this.controlador,
    required this.opciones,
    required this.habilitado,
    required this.alCambiar,
    this.errorServidor,
  });

  final TextEditingController controlador;
  final List<String> opciones;
  final bool habilitado;
  final VoidCallback alCambiar;
  final String? errorServidor;

  static const int maximo = 60;

  @override
  State<BuscadorOcupacion> createState() => _BuscadorOcupacionState();
}

class _BuscadorOcupacionState extends State<BuscadorOcupacion> {
  final _foco = FocusNode();
  bool _tocado = false;

  @override
  void initState() {
    super.initState();
    _foco.addListener(_alCambiarFoco);
  }

  @override
  void dispose() {
    _foco.removeListener(_alCambiarFoco);
    _foco.dispose();
    super.dispose();
  }

  void _alCambiarFoco() {
    if (_foco.hasFocus) return;
    final exacta = opcionDelCatalogo(widget.opciones, widget.controlador.text);
    if (exacta != null && exacta != widget.controlador.text) {
      widget.controlador.value = TextEditingValue(
        text: exacta,
        selection: TextSelection.collapsed(offset: exacta.length),
      );
    }
    setState(() => _tocado = true);
  }

  String? _validar(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Elige tu ocupación.';
    if (widget.opciones.isEmpty) return null; // el aviso de carga ya lo dice
    return opcionDelCatalogo(widget.opciones, t) == null
        ? 'Elige una ocupación de la lista.'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final colores = ColoresApp.de(context);
    return RawAutocomplete<String>(
      textEditingController: widget.controlador,
      focusNode: _foco,
      optionsBuilder: (valor) => filtrarCatalogo(widget.opciones, valor.text),
      onSelected: (_) {
        widget.alCambiar();
        _foco.unfocus();
      },
      fieldViewBuilder: (context, controlador, foco, alEnviar) =>
          TextFormField(
        key: const ValueKey('registro-ocupacion'),
        controller: controlador,
        focusNode: foco,
        enabled: widget.habilitado,
        textInputAction: TextInputAction.next,
        textCapitalization: TextCapitalization.sentences,
        inputFormatters:
            Entrada.texto.formatos(maximo: BuscadorOcupacion.maximo),
        autovalidateMode: _tocado
            ? AutovalidateMode.always
            : AutovalidateMode.onUserInteraction,
        validator: (v) => _tocado ? _validar(v) : null,
        forceErrorText: widget.errorServidor,
        decoration: const InputDecoration(
          labelText: 'Ocupación',
          helperText: 'Escribe y elige de la lista.',
          errorMaxLines: 2,
          suffixIcon: Icon(Icons.search),
        ),
        onChanged: (_) => widget.alCambiar(),
        onFieldSubmitted: (_) => alEnviar(),
      ),
      optionsViewBuilder: (context, alElegir, opciones) {
        final q = claveBusqueda(widget.controlador.text);
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: colores.superficie,
            elevation: 4,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: colores.linea),
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(4)),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: 264,
                maxWidth: MediaQuery.sizeOf(context).width - 2 * Esp.margen,
              ),
              child: opciones.isEmpty
                  ? const SizedBox.shrink()
                  : ListView(
                      padding: const EdgeInsets.symmetric(vertical: Esp.x1),
                      shrinkWrap: true,
                      children: [
                        for (final o in opciones)
                          InkWell(
                            key: ValueKey('ocupacion-$o'),
                            onTap: () => alElegir(o),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: Esp.x4, vertical: Esp.x3),
                              child: _Resaltado(
                                opcion: o,
                                busqueda: q,
                                estilo: estiloTexto(
                                    tamano: Escala.s16, color: colores.texto),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// La opción con la parte que coincide con lo escrito en negritas.
class _Resaltado extends StatelessWidget {
  const _Resaltado(
      {required this.opcion, required this.busqueda, required this.estilo});

  final String opcion;
  final String busqueda;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    // claveBusqueda conserva la longitud de cada letra (solo quita acentos)
    final i =
        busqueda.isEmpty ? -1 : claveBusqueda(opcion).indexOf(busqueda);
    if (i < 0 || claveBusqueda(opcion).length != opcion.length) {
      return Text(opcion, style: estilo);
    }
    return Text.rich(
      TextSpan(style: estilo, children: [
        TextSpan(text: opcion.substring(0, i)),
        TextSpan(
          text: opcion.substring(i, i + busqueda.length),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        TextSpan(text: opcion.substring(i + busqueda.length)),
      ]),
    );
  }
}
