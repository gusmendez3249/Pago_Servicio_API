import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_theme.dart';
import '../../../core/error/mensajes_error.dart';
import '../../../core/http/result.dart';
import '../../../core/router/app_router.dart';
import '../../../shared/entrada/entrada.dart';
import '../../../shared/widgets/banner_mensaje.dart';
import '../../../shared/widgets/enlace.dart';
import '../../../shared/widgets/ficha_datos.dart';
import '../../../shared/widgets/indicador_pasos.dart';
import '../../auth/presentation/screens/login_screen.dart';
import '../../catalogo/domain/utils/formato_catalogo.dart';
import '../data/registro_remote_datasource.dart';
import '../domain/calculo_identidad.dart';
import 'buscador_ocupacion.dart';
import '../domain/reglas_registro.dart';

const List<String> _pasos = [
  'Tus datos',
  'Contacto y domicilio',
  'Trabajo',
  'Acceso',
];

/// Campos de cada paso: para llevar al usuario al paso de un campo rechazado.
const List<List<String>> _camposPorPaso = [
  [
    'nombre', 'segundoNombre', 'tercerNombre', 'apellidoPaterno', //
    'apellidoMaterno', 'fechaNacimiento', 'sexo', 'estadoCivil', //
    'nacionalidad', 'estadoNacimiento', 'curp', 'rfc',
  ],
  [
    'correo', 'telefono', 'codigoPostal', 'estado', 'municipio', 'colonia', //
    'calle', 'numeroExterior', 'numeroInterior',
  ],
  ['ocupacion', 'empresa', 'rangoIngreso'],
  ['password'],
];

/// Campo que reporta el backend → campo del formulario.
const Map<String, String> _campoDe = {
  'datosPersonales.nombre': 'nombre',
  'datosPersonales.segundoNombre': 'segundoNombre',
  'datosPersonales.tercerNombre': 'tercerNombre',
  'datosPersonales.apellidoPaterno': 'apellidoPaterno',
  'datosPersonales.apellidoMaterno': 'apellidoMaterno',
  'datosPersonales.fechaNacimiento': 'fechaNacimiento',
  'datosPersonales.sexo': 'sexo',
  'datosPersonales.estadoCivil': 'estadoCivil',
  'datosPersonales.nacionalidad': 'nacionalidad',
  'datosPersonales.curp': 'curp',
  'datosPersonales.rfc': 'rfc',
  'datosContacto.correo': 'correo',
  'datosContacto.telefonoMovil': 'telefono',
  'domicilio.calle': 'calle',
  'domicilio.numeroExterior': 'numeroExterior',
  'domicilio.numeroInterior': 'numeroInterior',
  'domicilio.colonia': 'colonia',
  'domicilio.municipio': 'municipio',
  'domicilio.estado': 'estado',
  'domicilio.codigoPostal': 'codigoPostal',
  'informacionLaboral.ocupacion': 'ocupacion',
  'informacionLaboral.ocupacionDelCatalogo': 'ocupacion',
  'informacionLaboral.empresa': 'empresa',
  'informacionLaboral.rangoIngreso': 'rangoIngreso',
  'informacionLaboral.rangoIngresoDelCatalogo': 'rangoIngreso',
  'loginCredenciales.password': 'password',
};

const List<String> _controles = [
  'nombre', 'segundoNombre', 'tercerNombre', 'apellidoPaterno', //
  'apellidoMaterno', 'curp', 'rfc', 'correo', 'telefono', 'calle', //
  'numeroExterior', 'numeroInterior', 'colonia', 'municipio', 'estado', //
  'codigoPostal', 'ocupacion', 'empresa', //
  'password', 'confirmacion', 'fechaNacimiento', 'homoclaveCurp', //
  'homoclaveRfc',
];

/// Estado de la consulta del código postal.
enum EstadoCodigoPostal { vacio, buscando, encontrado, noExiste, sinServicio }

/// Crear cuenta: registro público en 4 pasos. La cuenta nace con saldo $0.00
/// y solo un administrador puede recargarla.
class RegistroScreen extends ConsumerStatefulWidget {
  const RegistroScreen({super.key, this.hoy});

  /// Fecha de referencia para la mayoría de edad (pruebas).
  final DateTime? hoy;

  @override
  ConsumerState<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends ConsumerState<RegistroScreen> {
  final _formKeys = List.generate(4, (_) => GlobalKey<FormState>());
  final Map<String, TextEditingController> _c = {
    for (final k in _controles) k: TextEditingController(),
  };
  DateTime? _nacimiento;
  String? _sexo;
  String? _estadoCivil;
  String _nacionalidad = 'MEXICANA';

  /// Estado de nacimiento: forma parte de la CURP (posiciones 12 y 13).
  String? _entidad;

  /// Catálogos del perfil laboral (vienen del backend, la única fuente).
  List<String> _ocupaciones = const [];
  List<RangoIngreso> _rangos = const [];
  String? _rango;
  bool _catalogosFallaron = false;

  /// Escribir la CURP o el RFC completos (casos especiales).
  bool _curpManual = false;
  bool _rfcManual = false;
  List<String> _nacionalidades = const ['MEXICANA'];

  int _paso = 0;
  bool _enviando = false;
  bool _verPassword = false;
  String? _error;
  Map<String, String> _rechazados = const {};
  CuentaCreada? _creada;

  /// Código postal: llena estado y municipio y habilita el catálogo de colonias.
  EstadoCodigoPostal _estadoCp = EstadoCodigoPostal.vacio;
  List<String> _colonias = const [];
  String? _colonia;
  int _consultaCp = 0;
  String _ultimoCp = '';

  DateTime get _hoy => widget.hoy ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    Future.microtask(_cargarNacionalidades);
    Future.microtask(_cargarCatalogos);
    _c['codigoPostal']!.addListener(_alCambiarCp);
  }

  /// Con 5 dígitos consulta el catálogo; con menos, limpia lo que dependía del
  /// código anterior.
  Future<void> _alCambiarCp() async {
    final cp = _c['codigoPostal']!.text;
    if (cp == _ultimoCp) return;
    _ultimoCp = cp;
    final consulta = ++_consultaCp;
    if (!RegExp(r'^[0-9]{5}$').hasMatch(cp)) {
      setState(() {
        _estadoCp = EstadoCodigoPostal.vacio;
        _colonias = const [];
        _colonia = null;
        _c['estado']!.clear();
        _c['municipio']!.clear();
        _c['colonia']!.clear();
      });
      return;
    }
    setState(() => _estadoCp = EstadoCodigoPostal.buscando);
    final r = await ref.read(registroDatasourceProvider).codigoPostal(cp);
    if (!mounted || consulta != _consultaCp) return;
    setState(() {
      switch (r) {
        case Ok<CodigoPostal>(:final data):
          _c['estado']!.text = data.estado;
          _c['municipio']!.text = data.municipio;
          _colonias = data.colonias;
          // Con una sola colonia se elige sola
          _colonia = data.colonias.length == 1
              ? data.colonias.first
              : (data.colonias.contains(_colonia) ? _colonia : null);
          _estadoCp = EstadoCodigoPostal.encontrado;
        case Failure(:final httpStatus):
          _colonias = const [];
          _colonia = null;
          if (httpStatus == 404) {
            _c['estado']!.clear();
            _c['municipio']!.clear();
            _estadoCp = EstadoCodigoPostal.noExiste;
          } else {
            // Sin catálogo: se escriben estado, municipio y colonia a mano
            _estadoCp = EstadoCodigoPostal.sinServicio;
          }
      }
    });
    _limpiar('estado');
    _limpiar('municipio');
  }

  bool get _lugarDeSoloLectura => _estadoCp != EstadoCodigoPostal.sinServicio;

  bool _cargandoCatalogos = false;

  /// Pide lo que falte de los catálogos; si falla lo reintenta solo (a los 3
  /// y 8 segundos): el servidor puede estar despertando.
  Future<void> _cargarCatalogos(
      {List<Duration> esperas = const [
        Duration(seconds: 3),
        Duration(seconds: 8),
      ]}) async {
    if (_cargandoCatalogos) return;
    _cargandoCatalogos = true;
    try {
      final datos = ref.read(registroDatasourceProvider);
      for (var intento = 0;; intento++) {
        final ocupaciones = _ocupaciones.isEmpty ? await datos.ocupaciones() : null;
        final rangos = _rangos.isEmpty ? await datos.rangosIngreso() : null;
        if (!mounted) return;
        setState(() {
          if (ocupaciones is Ok<List<String>>) _ocupaciones = ocupaciones.data;
          if (rangos is Ok<List<RangoIngreso>>) _rangos = rangos.data;
        });
        final faltan = _ocupaciones.isEmpty || _rangos.isEmpty;
        if (!faltan || intento >= esperas.length) {
          setState(() => _catalogosFallaron = faltan);
          return;
        }
        await Future<void>.delayed(esperas[intento]);
        if (!mounted) return;
      }
    } finally {
      _cargandoCatalogos = false;
    }
  }

  Future<void> _cargarNacionalidades() async {
    final r = await ref.read(registroDatasourceProvider).nacionalidades();
    if (r is Ok<List<String>> && r.data.isNotEmpty && mounted) {
      setState(() {
        _nacionalidades = r.data;
        if (!_nacionalidades.contains(_nacionalidad)) {
          _nacionalidad = _nacionalidades.first;
        }
      });
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _t(String k) => _c[k]!.text.trim();

  void _limpiar(String campo) {
    if (_error == null && !_rechazados.containsKey(campo)) return;
    setState(() {
      _error = null;
      _rechazados = Map.of(_rechazados)..remove(campo);
    });
  }

  String? _rechazo(String campo) => _rechazados[campo];

  // ------------------------------------------------------ CURP y RFC calculados

  DatosIdentidad get _datosIdentidad => DatosIdentidad(
        nombre: _t('nombre'),
        segundoNombre: _t('segundoNombre'),
        apellidoPaterno: _t('apellidoPaterno'),
        apellidoMaterno: _t('apellidoMaterno'),
        nacimiento: _nacimiento,
        sexo: _sexo,
        entidad: _entidad,
      );

  /// Con sexo «Otro» la CURP no se puede calcular: se escribe completa.
  bool get _curpModoManual => _curpManual || _sexo == 'OTRO';

  String _curpFinal() => _curpModoManual
      ? _t('curp').toUpperCase()
      : curpCompleta(_datosIdentidad, _t('homoclaveCurp')) ?? '';

  String _rfcFinal() {
    if (_rfcManual) return _t('rfc').toUpperCase();
    final prefijo = prefijoRfc(_datosIdentidad);
    final h = _t('homoclaveRfc').toUpperCase();
    return prefijo != null && homoclaveRfcValida(h) ? '$prefijo$h' : '';
  }

  String? _validarHomoclaveCurp(String? v) {
    if (prefijoCurp(_datosIdentidad) == null) {
      return 'Completa tu nombre, apellidos, fecha de nacimiento, sexo y '
          'estado de nacimiento para calcular tu CURP.';
    }
    final dif = (v ?? '').trim().toUpperCase();
    if (dif.isEmpty) {
      return 'Escribe el carácter que falta de tu CURP (el penúltimo).';
    }
    if (diferenciadorValido(dif, _nacimiento)) return null;
    return (_nacimiento?.year ?? 2000) < 2000
        ? 'Si naciste antes del 2000, es un número del 0 al 9.'
        : 'Si naciste desde el 2000, es una letra de la A a la Z.';
  }

  String? _validarHomoclaveRfc(String? v) {
    if (prefijoRfc(_datosIdentidad) == null) {
      return 'Completa tu nombre, apellidos y fecha de nacimiento para '
          'calcular tu RFC.';
    }
    final h = (v ?? '').trim().toUpperCase();
    if (h.isEmpty) return 'Escribe los 3 caracteres de tu homoclave.';
    return homoclaveRfcValida(h)
        ? null
        : 'La homoclave tiene 3 letras o números.';
  }

  /// Partes calculadas de la CURP, con lo que significa cada una.
  List<(String, String)> _segmentosCurp() {
    final p = prefijoCurp(_datosIdentidad);
    String parte(int i, int f) => p == null ? '·' * (f - i) : p.substring(i, f);
    return [
      (parte(0, 4), 'Iniciales'),
      (parte(4, 10), 'Fecha'),
      (parte(10, 11), 'Sexo'),
      (parte(11, 13), 'Estado'),
      (parte(13, 16), 'Letras'),
    ];
  }

  List<(String, String)> _segmentosRfc() {
    final p = prefijoRfc(_datosIdentidad);
    return [
      (p == null ? '····' : p.substring(0, 4), 'Iniciales'),
      (p == null ? '······' : p.substring(4, 10), 'Fecha'),
    ];
  }

  /// CURP o RFC por partes: cada parte calculada en gris con su significado
  /// debajo y una sola casilla blanca para lo que solo sabe la persona.
  Widget _claveCalculada({
    required String k,
    required String etiqueta,
    required List<(String, String)> segmentos,
    required int largo,
    required String pieEntrada,
    required String ayuda,
    required String? Function(String?) validador,
    (String, String)? sufijo,
  }) {
    final colores = ColoresApp.de(context);
    final estiloValor = estiloTexto(
      tamano: Escala.s16,
      peso: FontWeight.w500,
      color: colores.textoSecundario,
      cifras: true,
      espaciado: 0.5,
    );
    final estiloPie = estiloTexto(
      tamano: 11,
      color: colores.textoSecundario,
    );
    Widget segmento(String valor, String pie) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(valor, style: estiloValor),
            const SizedBox(height: 2),
            Text(pie, style: estiloPie),
          ],
        );

    return FormField<String>(
      key: ValueKey('registro-$k-campo'),
      initialValue: _c[k]!.text,
      validator: (_) => validador(_c[k]!.text),
      forceErrorText: _rechazo(k),
      builder: (campo) {
        final error = campo.errorText;
        final linea = error != null ? colores.error : colores.lineaFuerte;
        final entrada = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: largo == 1 ? 34 : 58,
              child: TextField(
                key: ValueKey('registro-$k'),
                controller: _c[k],
                enabled: !_enviando,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: Entrada.curp.formatos(maximo: largo),
                autocorrect: false,
                enableSuggestions: false,
                style: estiloTexto(
                  tamano: Escala.s16,
                  peso: FontWeight.w700,
                  color: colores.texto,
                  cifras: true,
                  espaciado: 0.5,
                ),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: colores.superficie,
                  hintText: '·' * largo,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: UnderlineInputBorder(
                    borderSide: BorderSide(color: colores.texto, width: 2),
                  ),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: colores.texto, width: 2),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: colores.texto, width: 3),
                  ),
                ),
                onChanged: (v) {
                  campo.didChange(v);
                  setState(() {});
                  _limpiar(k);
                  _limpiar(k == 'homoclaveCurp' ? 'curp' : 'rfc');
                },
              ),
            ),
            const SizedBox(height: 2),
            Text(pieEntrada,
                style: estiloPie.copyWith(
                    color: colores.texto, fontWeight: FontWeight.w600)),
          ],
        );
        final partes = [
          for (final (valor, pie) in segmentos) segmento(valor, pie),
          entrada,
          if (sufijo != null) segmento(sufijo.$1, sufijo.$2),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: Esp.x2),
              child: Text(etiqueta,
                  style: estiloTexto(
                      tamano: Escala.s13, color: colores.textoSecundario)),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: colores.fondo,
                border: Border(bottom: BorderSide(color: linea)),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(Esp.x3),
                // Cabe en una línea: si el teléfono es muy angosto se reduce
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < partes.length; i++) ...[
                        if (i > 0) SizedBox(width: segmentos.length > 2 ? 10 : 14),
                        partes[i],
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: Esp.x2),
              child: Text(
                error ?? ayuda,
                style: estiloTexto(
                  tamano: Escala.s13,
                  altura: 1.35,
                  color: error != null ? colores.error : colores.textoSecundario,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ------------------------------------------------------------ validadores

  /// Primer, segundo y tercer nombre: uno por campo, sin espacios.
  String? Function(String?) _nombre({bool requerido = true}) {
    return (v) {
      final t = (v ?? '').trim();
      if (t.isEmpty) return requerido ? 'Escribe tu nombre.' : null;
      if (t.contains(' ')) {
        return 'Escribe un solo nombre, sin espacios. El siguiente va en su '
            'propio campo.';
      }
      return nombreSimpleValido(t)
          ? null
          : 'Usa de $nombreMin a $nombreMax letras.';
    };
  }

  String? _apellido(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Este dato es obligatorio.';
    return apellidoValido(t)
        ? null
        : 'Usa de $apellidoMin a $apellidoMax letras, con un solo espacio '
            'entre palabras.';
  }

  String? Function(String?) _texto(int max, {bool requerido = true}) {
    return (v) {
      final t = (v ?? '').trim();
      if (t.isEmpty) return requerido ? 'Este dato es obligatorio.' : null;
      if (t.length > max) return 'Máximo $max caracteres.';
      return patronTextoSeguro.hasMatch(t) ? null : 'Quita los símbolos < y >.';
    };
  }

  String? _validarFecha(String? _) {
    final f = _nacimiento;
    if (f == null) return 'Indica tu fecha de nacimiento.';
    final anios = edad(f, _hoy);
    if (anios < 18) return 'Debes ser mayor de edad para abrir una cuenta.';
    return anios > 120 ? 'Revisa el año de nacimiento.' : null;
  }

  String? _validarCurp(String? v) {
    final t = (v ?? '').trim().toUpperCase();
    if (t.isEmpty) return 'Escribe tu CURP.';
    return switch (errorCurp(t, _nacimiento, _sexo)) {
      ErrorCurp.formato =>
        'La CURP tiene 18 caracteres. Revísala en tu acta o credencial.',
      ErrorCurp.digito => 'La CURP no es válida. Revisa el último carácter.',
      ErrorCurp.fecha => 'La CURP no coincide con tu fecha de nacimiento.',
      ErrorCurp.sexo => 'La CURP no coincide con el sexo que elegiste.',
      null => null,
    };
  }

  String? _validarRfc(String? v) {
    final t = (v ?? '').trim().toUpperCase();
    if (t.isEmpty) return 'Escribe tu RFC.';
    return switch (errorRfc(t, _curpFinal())) {
      ErrorRfc.formato => 'El RFC tiene 13 caracteres, con homoclave.',
      ErrorRfc.generico => 'Usa tu RFC personal, no el genérico.',
      ErrorRfc.curp => 'El RFC no corresponde a tu CURP.',
      null => null,
    };
  }

  // ------------------------------------------------------------ navegación

  void _continuar() {
    FocusScope.of(context).unfocus();
    if (!(_formKeys[_paso].currentState?.validate() ?? false)) return;
    if (_paso < 3) {
      setState(() {
        _paso++;
        _error = null;
      });
      // Al llegar al paso del trabajo sin catálogos se vuelven a pedir
      if (_paso == 2 && _catalogosFallaron) _cargarCatalogos();
    } else {
      _crear();
    }
  }

  void _atras() => setState(() {
        _paso--;
        _error = null;
      });

  Future<void> _elegirFecha() async {
    final hoy = _hoy;
    final elegida = await showDatePicker(
      context: context,
      initialDate: _nacimiento ?? DateTime(hoy.year - 25, hoy.month, hoy.day),
      // Solo fechas de personas de 18 a 100 años
      firstDate: DateTime(hoy.year - 100, hoy.month, hoy.day),
      lastDate: DateTime(hoy.year - 18, hoy.month, hoy.day),
      helpText: 'Fecha de nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
      fieldLabelText: 'Fecha',
    );
    if (elegida == null || !mounted) return;
    setState(() {
      _nacimiento = elegida;
      _c['fechaNacimiento']!.text = '${elegida.day.toString().padLeft(2, '0')}/'
          '${elegida.month.toString().padLeft(2, '0')}/${elegida.year}';
    });
    _limpiar('fechaNacimiento');
  }

  Future<void> _crear() async {
    if (_enviando) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    final r =
        await ref.read(registroDatasourceProvider).registrar(_solicitud());
    if (!mounted) return;
    setState(() => _enviando = false);
    switch (r) {
      case Ok<CuentaCreada>(:final data):
        for (final k in ['password', 'confirmacion']) {
          _c[k]!.clear();
        }
        setState(() => _creada = data);
      case Failure():
        if (r.tipo == TipoFallo.validacion && r.campos.isNotEmpty) {
          final rechazos = <String, String>{
            for (final c in r.campos)
              if (_campoDe[c.campo] != null)
                _campoDe[c.campo]!: 'Revisa este dato.',
          };
          if (rechazos.containsKey('curp') && !_curpModoManual) {
            rechazos['homoclaveCurp'] = rechazos['curp']!;
          }
          if (rechazos.containsKey('rfc') && !_rfcManual) {
            rechazos['homoclaveRfc'] = rechazos['rfc']!;
          }
          final paso =
              _camposPorPaso.indexWhere((cs) => cs.any(rechazos.containsKey));
          setState(() {
            _rechazados = rechazos;
            _error = 'Revisa los datos marcados.';
            if (paso >= 0) _paso = paso;
          });
          return;
        }
        setState(() {
          _error = r.httpStatus == 409
              ? 'Alguno de tus datos (CURP, RFC, correo o usuario) ya está '
                  'registrado. Si ya tienes cuenta, inicia sesión.'
              : mensajeDeFallo(r);
        });
    }
  }

  Map<String, Object?> _solicitud() {
    final f = _nacimiento!;
    final fecha = '${f.year.toString().padLeft(4, '0')}-'
        '${f.month.toString().padLeft(2, '0')}-'
        '${f.day.toString().padLeft(2, '0')}';
    return {
      'bandera': 1,
      'datosPersonales': {
        'nombre': _t('nombre'),
        if (_t('segundoNombre').isNotEmpty)
          'segundoNombre': _t('segundoNombre'),
        if (_t('tercerNombre').isNotEmpty) 'tercerNombre': _t('tercerNombre'),
        'apellidoPaterno': _t('apellidoPaterno'),
        'apellidoMaterno': _t('apellidoMaterno'),
        'fechaNacimiento': fecha,
        'curp': _curpFinal(),
        'rfc': _rfcFinal(),
        'sexo': _sexo,
        'nacionalidad': _nacionalidad,
        'estadoCivil': _estadoCivil,
      },
      'datosContacto': {
        'correo': _t('correo').toLowerCase(),
        'telefonoMovil': int.parse(_t('telefono').replaceAll(' ', '')),
      },
      'domicilio': {
        'calle': _t('calle'),
        'numeroExterior': _t('numeroExterior'),
        if (_t('numeroInterior').isNotEmpty)
          'numeroInterior': _t('numeroInterior'),
        'colonia': _estadoCp == EstadoCodigoPostal.sinServicio
            ? _t('colonia')
            : (_colonia ?? ''),
        'municipio': _t('municipio'),
        'estado': _t('estado'),
        'codigoPostal': _t('codigoPostal'),
        'pais': 'MEXICO',
      },
      'informacionLaboral': {
        'ocupacion': _t('ocupacion'),
        'empresa': _t('empresa'),
        'rangoIngreso': _rango,
      },
      'loginCredenciales': {
        'password': _c['password']!.text,
      },
    };
  }

  // ------------------------------------------------------------ vista

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width;
    final colores = ColoresApp.de(context);
    final contenido = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: _creada == null ? _formulario(context) : _exito(context, _creada!),
    );
    // Misma marca y foto que el inicio de sesión.
    return AnnotatedRegion(
      value: kBarraEstadoSobreNegro,
      child: Scaffold(
        backgroundColor: colores.superficie,
        body: ancho >= kAnchoLoginAncho
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [MarcaLogin(), Expanded(child: FotoLogin())],
                    ),
                  ),
                  Expanded(
                    child: SafeArea(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.all(Esp.x12),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: contenido,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const MarcaLogin(),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          Esp.margenLogin,
                          Esp.x8,
                          Esp.margenLogin,
                          Esp.x8,
                        ),
                        child: contenido,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _titulo(BuildContext context, String texto) {
    return Semantics(
      header: true,
      child: Text(
        texto,
        style: estiloTitular(
          tamano: Escala.s40,
          color: ColoresApp.de(context).texto,
        ),
      ),
    );
  }

  Widget _formulario(BuildContext context) {
    final colores = ColoresApp.de(context);
    final campos = switch (_paso) {
      0 => _pasoDatos(),
      1 => _pasoContacto(),
      2 => _pasoTrabajo(),
      _ => _pasoAcceso(colores),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(context, 'Crear cuenta'),
        const SizedBox(height: Esp.x6),
        IndicadorPasos(actual: _paso + 1, etiquetas: _pasos),
        const SizedBox(height: Esp.x6),
        if (_error != null) ...[
          BannerMensaje(tipo: TipoBanner.error, mensaje: _error!),
          const SizedBox(height: Esp.x4),
        ],
        Form(
          key: _formKeys[_paso],
          // Errores en vivo: cada campo se valida en cuanto se escribe en él
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < campos.length; i++) ...[
                if (i > 0) const SizedBox(height: Esp.x4),
                campos[i],
              ],
            ],
          ),
        ),
        const SizedBox(height: Esp.x6),
        FilledButton(
          onPressed: _enviando ? null : _continuar,
          child: _enviando
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: Medidas.giro,
                      width: Medidas.giro,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colores.textoSecundario,
                      ),
                    ),
                    const SizedBox(width: Esp.x3),
                    const Flexible(child: Text('Creando tu cuenta…')),
                  ],
                )
              : Text(_paso == 3 ? 'Crear cuenta' : 'Continuar'),
        ),
        if (_paso > 0) ...[
          const SizedBox(height: Esp.x3),
          OutlinedButton(
            onPressed: _enviando ? null : _atras,
            child: const Text('Atrás'),
          ),
        ],
        const SizedBox(height: Esp.x6),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '¿Ya tienes cuenta? ',
              style: estiloTexto(
                tamano: Escala.s14,
                color: colores.textoSecundario,
              ),
            ),
            Enlace(
              texto: 'Inicia sesión',
              alTocar: () => context.go(Rutas.login),
            ),
          ],
        ),
      ],
    );
  }

  Widget _campo(
    String k,
    String etiqueta, {
    required Entrada entrada,
    String? Function(String?)? validador,
    TextInputType? teclado,
    int? enteros,
    List<String>? autofill,
    bool mayusculas = false,
    String? ayuda,
    int? maximo,
    bool soloLectura = false,
    String? prefijo,
  }) {
    return TextFormField(
      key: ValueKey('registro-$k'),
      controller: _c[k],
      enabled: !_enviando,
      readOnly: soloLectura,
      keyboardType: teclado,
      textCapitalization: mayusculas || entrada.mayusculas
          ? TextCapitalization.characters
          : TextCapitalization.none,
      inputFormatters: entrada.formatos(maximo: maximo, enteros: enteros),
      autofillHints: autofill,
      autocorrect: false,
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: etiqueta,
        helperText: ayuda,
        helperMaxLines: 2,
        errorMaxLines: 3,
        prefixIcon: prefijo == null
            ? null
            : _PrefijoFijo(texto: prefijo),
        prefixIconConstraints: const BoxConstraints(minWidth: 0),
      ),
      validator: validador,
      forceErrorText: _rechazo(k),
      onChanged: (_) {
        // Nombres y apellidos recalculan la CURP y el RFC en pantalla
        setState(() {});
        _limpiar(k);
      },
    );
  }

  Widget _lista(
    String k,
    String etiqueta,
    String? valor,
    Map<String, String> opciones,
    ValueChanged<String?> alCambiar,
  ) {
    return DropdownButtonFormField<String>(
      key: ValueKey('registro-$k'),
      initialValue: valor,
      isExpanded: true,
      decoration: InputDecoration(labelText: etiqueta),
      items: [
        for (final e in opciones.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      validator: (v) => v == null ? 'Elige una opción.' : null,
      forceErrorText: _rechazo(k),
      onChanged: _enviando
          ? null
          : (v) {
              alCambiar(v);
              _limpiar(k);
            },
    );
  }

  List<Widget> _pasoDatos() => [
        _campo('nombre', 'Primer nombre',
            entrada: Entrada.nombreSimple,
            validador: _nombre(),
            autofill: const [AutofillHints.givenName]),
        _campo('segundoNombre', 'Segundo nombre (opcional)',
            entrada: Entrada.nombreSimple,
            validador: _nombre(requerido: false),
            autofill: const [AutofillHints.middleName]),
        _campo('tercerNombre', 'Tercer nombre (opcional)',
            entrada: Entrada.nombreSimple,
            validador: _nombre(requerido: false)),
        _campo('apellidoPaterno', 'Apellido paterno',
            entrada: Entrada.nombre,
            maximo: apellidoMax,
            validador: _apellido,
            autofill: const [AutofillHints.familyName]),
        _campo('apellidoMaterno', 'Apellido materno',
            entrada: Entrada.nombre, maximo: apellidoMax, validador: _apellido),
        TextFormField(
          key: const ValueKey('registro-fechaNacimiento'),
          controller: _c['fechaNacimiento'],
          readOnly: true,
          enabled: !_enviando,
          decoration: const InputDecoration(
            labelText: 'Fecha de nacimiento',
            suffixIcon: Icon(Icons.calendar_today_outlined),
          ),
          validator: _validarFecha,
          forceErrorText: _rechazo('fechaNacimiento'),
          onTap: _elegirFecha,
        ),
        _lista(
          'sexo',
          'Sexo',
          _sexo,
          const {
            'FEMENINO': 'Femenino',
            'MASCULINO': 'Masculino',
            'OTRO': 'Otro'
          },
          (v) => setState(() => _sexo = v),
        ),
        _lista(
          'estadoCivil',
          'Estado civil',
          _estadoCivil,
          const {
            'SOLTERO': 'Soltero(a)',
            'CASADO': 'Casado(a)',
            'UNION LIBRE': 'Unión libre',
            'DIVORCIADO': 'Divorciado(a)',
            'VIUDO': 'Viudo(a)',
          },
          (v) => setState(() => _estadoCivil = v),
        ),
        _lista(
          'nacionalidad',
          'Nacionalidad',
          _nacionalidad,
          {for (final n in _nacionalidades) n: n},
          (v) => setState(() => _nacionalidad = v ?? 'MEXICANA'),
        ),
        _lista(
          'estadoNacimiento',
          'Estado de nacimiento',
          _entidad,
          {for (final e in entidadesNacimiento) e.clave: e.nombre},
          (v) => setState(() => _entidad = v),
        ),
        if (_curpModoManual) ...[
          _campo('curp', 'CURP',
              entrada: Entrada.curp,
              validador: _validarCurp,
              mayusculas: true,
              maximo: 18,
              ayuda: _sexo == 'OTRO'
                  ? 'Con sexo «Otro» escribe tu CURP completa, tal como '
                      'aparece en tu constancia.'
                  : 'Escríbela completa, tal como aparece en tu constancia.'),
          if (_sexo != 'OTRO')
            Align(
              alignment: Alignment.centerLeft,
              child: Enlace(
                texto: 'Calcularla con mis datos',
                alTocar: () => setState(() {
                  _curpManual = false;
                  _c['curp']!.clear();
                }),
              ),
            ),
        ] else ...[
          _claveCalculada(
            k: 'homoclaveCurp',
            etiqueta: 'CURP',
            segmentos: _segmentosCurp(),
            largo: 1,
            pieEntrada: 'Tú',
            sufijo: (
              () {
                final p = prefijoCurp(_datosIdentidad);
                final dif = _t('homoclaveCurp').toUpperCase();
                return p != null && dif.length == 1
                    ? digitoVerificadorCurp('$p$dif') ?? '·'
                    : '·';
              }(),
              'Dígito'
            ),
            ayuda: 'La calculamos con tus datos. Escribe solo el penúltimo '
                'carácter de tu CURP; el último lo ponemos nosotros.',
            validador: _validarHomoclaveCurp,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Enlace(
              texto: 'Mi CURP es distinta: escribirla completa',
              alTocar: () => setState(() {
                _curpManual = true;
                _c['homoclaveCurp']!.clear();
              }),
            ),
          ),
        ],
        if (_rfcManual) ...[
          _campo('rfc', 'RFC con homoclave',
              entrada: Entrada.rfc,
              validador: _validarRfc,
              mayusculas: true,
              maximo: 13),
          Align(
            alignment: Alignment.centerLeft,
            child: Enlace(
              texto: 'Calcularlo con mis datos',
              alTocar: () => setState(() {
                _rfcManual = false;
                _c['rfc']!.clear();
              }),
            ),
          ),
        ] else ...[
          _claveCalculada(
            k: 'homoclaveRfc',
            etiqueta: 'RFC con homoclave',
            segmentos: _segmentosRfc(),
            largo: 3,
            pieEntrada: 'Homoclave',
            ayuda: 'Lo calculamos con tus datos. Escribe solo tu homoclave: '
                'los 3 últimos caracteres de tu RFC.',
            validador: _validarHomoclaveRfc,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Enlace(
              texto: 'Mi RFC es distinto: escribirlo completo',
              alTocar: () => setState(() {
                _rfcManual = true;
                _c['homoclaveRfc']!.clear();
              }),
            ),
          ),
        ],
      ];

  List<Widget> _pasoContacto() => [
        _campo('correo', 'Correo electrónico',
            entrada: Entrada.correo,
            teclado: TextInputType.emailAddress,
            autofill: const [AutofillHints.email], validador: (v) {
          final t = (v ?? '').trim();
          if (t.isEmpty) return 'Escribe tu correo.';
          return t.length <= 100 && patronCorreo.hasMatch(t)
              ? null
              : 'Revisa tu correo (ejemplo: nombre@dominio.com).';
        }),
        _campo('telefono', 'Celular',
            entrada: Entrada.telefono,
            teclado: TextInputType.phone,
            prefijo: '+52',
            autofill: const [AutofillHints.telephoneNumberNational],
            validador: (v) {
          final t = (v ?? '').trim();
          if (t.isEmpty) return 'Escribe tu celular.';
          return RegExp(r'^[1-9][0-9]{2} [0-9]{3} [0-9]{4}$').hasMatch(t)
              ? null
              : 'El celular tiene 10 dígitos, sin el 0 ni el 1 al inicio.';
        }),
        _campo('codigoPostal', 'Código postal',
            entrada: Entrada.digitos,
            teclado: TextInputType.number,
            maximo: 5,
            ayuda: switch (_estadoCp) {
              EstadoCodigoPostal.buscando => 'Buscando tu código postal…',
              EstadoCodigoPostal.encontrado => null,
              EstadoCodigoPostal.sinServicio =>
                'No pudimos consultar el catálogo. Escribe tu estado, '
                    'municipio y colonia.',
              _ => 'Con él llenamos tu estado, municipio y colonias.',
            },
            autofill: const [AutofillHints.postalCode], validador: (v) {
          final t = (v ?? '').trim();
          if (t.isEmpty) return 'Escribe tu código postal.';
          if (!RegExp(r'^[0-9]{5}$').hasMatch(t)) {
            return 'El código postal tiene 5 dígitos.';
          }
          return _estadoCp == EstadoCodigoPostal.noExiste
              ? 'No encontramos ese código postal. Revísalo.'
              : null;
        }),
        _campo('estado', 'Estado',
            entrada: Entrada.lugar,
            soloLectura: _lugarDeSoloLectura,
            validador: _lugarDeSoloLectura ? null : _texto(100),
            autofill: const [AutofillHints.addressState]),
        _campo('municipio', 'Municipio o alcaldía',
            entrada: Entrada.lugar,
            soloLectura: _lugarDeSoloLectura,
            validador: _lugarDeSoloLectura ? null : _texto(100),
            autofill: const [AutofillHints.addressCity]),
        if (_estadoCp == EstadoCodigoPostal.sinServicio)
          _campo('colonia', 'Colonia',
              entrada: Entrada.domicilio, validador: _texto(100))
        else
          DropdownButtonFormField<String>(
            key: ValueKey('registro-colonia-${_colonias.length}-$_ultimoCp'),
            initialValue: _colonia,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Colonia',
              helperText: _estadoCp == EstadoCodigoPostal.encontrado
                  ? '${_colonias.length} '
                      '${_colonias.length == 1 ? 'colonia' : 'colonias'} en '
                      'este código postal.'
                  : 'Primero escribe tu código postal.',
            ),
            items: [
              for (final c in _colonias)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            validator: (v) =>
                _estadoCp == EstadoCodigoPostal.encontrado && v == null
                    ? 'Elige tu colonia.'
                    : null,
            forceErrorText: _rechazo('colonia'),
            onChanged: _enviando || _estadoCp != EstadoCodigoPostal.encontrado
                ? null
                : (v) {
                    setState(() => _colonia = v);
                    _limpiar('colonia');
                  },
          ),
        _campo('calle', 'Calle',
            entrada: Entrada.domicilio,
            maximo: calleMax,
            validador: _texto(calleMax),
            autofill: const [AutofillHints.streetAddressLine1]),
        _campo('numeroExterior', 'Número exterior',
            entrada: Entrada.digitos,
            teclado: TextInputType.number,
            maximo: 10, validador: (v) {
          final t = (v ?? '').trim();
          if (t.isEmpty) return 'Escribe tu número exterior.';
          return RegExp(r'^[0-9]{1,10}$').hasMatch(t)
              ? null
              : 'Solo números, hasta 10 dígitos.';
        }),
        _campo('numeroInterior', 'Número interior (opcional)',
            entrada: Entrada.numeroDomicilio,
            validador: _texto(20, requerido: false)),
      ];

  List<Widget> _pasoTrabajo() => [
        if (_catalogosFallaron)
          const BannerMensaje(
            tipo: TipoBanner.error,
            mensaje: 'No pudimos cargar las ocupaciones y los rangos de '
                'ingreso. Vuelve a intentarlo.',
          ),
        BuscadorOcupacion(
          key: const ValueKey('registro-ocupacion-buscador'),
          controlador: _c['ocupacion']!,
          opciones: _ocupaciones,
          habilitado: !_enviando,
          errorServidor: _rechazo('ocupacion'),
          alCambiar: () => _limpiar('ocupacion'),
        ),
        _campo('empresa', 'Empresa donde trabajas',
            entrada: Entrada.texto,
            validador: _texto(100),
            autofill: const [AutofillHints.organizationName]),
        _lista(
          'rangoIngreso',
          'Ingreso mensual aproximado',
          _rango,
          {for (final r in _rangos) r.codigo: r.etiqueta},
          (v) => setState(() => _rango = v),
        ),
      ];

  List<Widget> _pasoAcceso(ColoresApp colores) {
    Widget contrasena(
      String k,
      String etiqueta,
      String? Function(String?) validador,
    ) {
      return TextFormField(
        key: ValueKey('registro-$k'),
        controller: _c[k],
        enabled: !_enviando,
        obscureText: !_verPassword,
        enableSuggestions: false,
        autocorrect: false,
        autofillHints: const [AutofillHints.newPassword],
        inputFormatters: Entrada.password.formatos(),
        decoration: InputDecoration(
          labelText: etiqueta,
          errorMaxLines: 3,
          suffixIcon: IconButton(
            tooltip: _verPassword ? 'Ocultar contraseña' : 'Mostrar contraseña',
            icon: Icon(
              _verPassword
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: () => setState(() => _verPassword = !_verPassword),
          ),
        ),
        validator: validador,
        forceErrorText: _rechazo(k),
        onChanged: (_) => _limpiar(k),
      );
    }

    return [
      _UsuarioAsignado(
          usuario: usuarioBase(_t('nombre'), _t('apellidoPaterno'))),
      contrasena('password', 'Contraseña', (v) {
        if ((v ?? '').isEmpty) return 'Crea una contraseña.';
        return passwordValida(v!)
            ? null
            : 'Usa de 8 a 72 caracteres, con mayúscula, minúscula, número y '
                'un símbolo, sin espacios.';
      }),
      contrasena('confirmacion', 'Confirma la contraseña', (v) {
        if ((v ?? '').isEmpty) return 'Escribe otra vez tu contraseña.';
        return v != _c['password']!.text
            ? 'Las contraseñas no coinciden.'
            : null;
      }),
      Text(
        'Al iniciar sesión por primera vez configurarás una app autenticadora '
        '(Google o Microsoft Authenticator). Su código de 6 dígitos y tu '
        'contraseña te pedirán para entrar y para autorizar cada pago.',
        style: estiloTexto(tamano: Escala.s14, color: colores.textoSecundario),
      ),
    ];
  }

  Widget _exito(BuildContext context, CuentaCreada cuenta) {
    final colores = ColoresApp.de(context);
    final saldo = formatearMoneda(cuenta.saldoInicial);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _titulo(context, 'Tu cuenta está lista'),
        const SizedBox(height: Esp.x2),
        Text(
          'Ya puedes iniciar sesión con tu usuario y tu contraseña.',
          style: estiloTexto(
            tamano: Escala.s14,
            altura: 1.4,
            color: colores.textoSecundario,
          ),
        ),
        const SizedBox(height: Esp.x6),
        FichaDatos(
          filas: [
            FilaDato('Titular', cuenta.nombreCompleto),
            FilaDato('Usuario', cuenta.username),
            FilaDato('Número de cuenta', cuenta.numeroCuenta),
            FilaDato('Saldo disponible', saldo),
          ],
        ),
        const SizedBox(height: Esp.x6),
        BannerMensaje(
          tipo: TipoBanner.info,
          mensaje:
              'Tu cuenta inicia con saldo de $saldo. Para pagar servicios, '
              'pide una recarga en tu sucursal BanGus con tu número de cuenta.',
        ),
        const SizedBox(height: Esp.x6),
        FilledButton(
          onPressed: () => context.go(Rutas.login),
          child: const Text('Iniciar sesión'),
        ),
      ],
    );
  }
}

/// «+52» fijo a la izquierda del celular, separado con una línea fina.
class _PrefijoFijo extends StatelessWidget {
  const _PrefijoFijo({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final colores = ColoresApp.de(context);
    return Padding(
      padding: const EdgeInsets.only(right: Esp.x3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: colores.linea)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(right: Esp.x3),
          child: Text(
            texto,
            style: estiloTexto(
              tamano: Escala.s16,
              color: colores.textoSecundario,
              cifras: true,
            ),
          ),
        ),
      ),
    );
  }
}

/// Usuario que se asigna con el nombre: solo se muestra.
class _UsuarioAsignado extends StatelessWidget {
  const _UsuarioAsignado({required this.usuario});

  final String usuario;

  @override
  Widget build(BuildContext context) {
    final colores = ColoresApp.de(context);
    return Container(
      padding: const EdgeInsets.only(bottom: Esp.x3),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colores.linea)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu usuario',
              style: estiloTexto(
                  tamano: Escala.s13, color: colores.textoSecundario)),
          const SizedBox(height: Esp.x1),
          Text(
            usuario.isEmpty ? '—' : usuario,
            key: const ValueKey('registro-usuario'),
            style: estiloTexto(
                tamano: Escala.s20, peso: FontWeight.w600, color: colores.texto),
          ),
          const SizedBox(height: Esp.x1),
          Text('Con él iniciarás sesión.',
              style: estiloTexto(
                  tamano: Escala.s13, color: colores.textoSecundario)),
        ],
      ),
    );
  }
}
