/// Cálculo de la parte de la CURP y del RFC que sale de los datos de la
/// persona (Instructivo Normativo de la CURP de RENAPO y reglas del SAT para
/// personas físicas). Igual que la web. El usuario solo agrega lo que lo hace
/// único:
///  - CURP: el carácter diferenciador (posición 17); el dígito verificador
///    (18) se calcula.
///  - RFC: la homoclave de 3 caracteres.
library;

/// Entidades federativas con su clave de dos letras en la CURP.
const List<({String clave, String nombre})> entidadesNacimiento = [
  (clave: 'AS', nombre: 'Aguascalientes'),
  (clave: 'BC', nombre: 'Baja California'),
  (clave: 'BS', nombre: 'Baja California Sur'),
  (clave: 'CC', nombre: 'Campeche'),
  (clave: 'CL', nombre: 'Coahuila'),
  (clave: 'CM', nombre: 'Colima'),
  (clave: 'CS', nombre: 'Chiapas'),
  (clave: 'CH', nombre: 'Chihuahua'),
  (clave: 'DF', nombre: 'Ciudad de México'),
  (clave: 'DG', nombre: 'Durango'),
  (clave: 'GT', nombre: 'Guanajuato'),
  (clave: 'GR', nombre: 'Guerrero'),
  (clave: 'HG', nombre: 'Hidalgo'),
  (clave: 'JC', nombre: 'Jalisco'),
  (clave: 'MC', nombre: 'Estado de México'),
  (clave: 'MN', nombre: 'Michoacán'),
  (clave: 'MS', nombre: 'Morelos'),
  (clave: 'NT', nombre: 'Nayarit'),
  (clave: 'NL', nombre: 'Nuevo León'),
  (clave: 'OC', nombre: 'Oaxaca'),
  (clave: 'PL', nombre: 'Puebla'),
  (clave: 'QT', nombre: 'Querétaro'),
  (clave: 'QR', nombre: 'Quintana Roo'),
  (clave: 'SP', nombre: 'San Luis Potosí'),
  (clave: 'SL', nombre: 'Sinaloa'),
  (clave: 'SR', nombre: 'Sonora'),
  (clave: 'TC', nombre: 'Tabasco'),
  (clave: 'TS', nombre: 'Tamaulipas'),
  (clave: 'TL', nombre: 'Tlaxcala'),
  (clave: 'VZ', nombre: 'Veracruz'),
  (clave: 'YN', nombre: 'Yucatán'),
  (clave: 'ZS', nombre: 'Zacatecas'),
  (clave: 'NE', nombre: 'Nací en el extranjero'),
];

class DatosIdentidad {
  const DatosIdentidad({
    required this.nombre,
    this.segundoNombre,
    required this.apellidoPaterno,
    required this.apellidoMaterno,
    required this.nacimiento,
    required this.sexo,
    required this.entidad,
  });

  final String nombre;
  final String? segundoNombre;
  final String apellidoPaterno;
  final String apellidoMaterno;
  final DateTime? nacimiento;

  /// 'MASCULINO' | 'FEMENINO' (con 'OTRO' la CURP se escribe completa).
  final String? sexo;

  /// Clave de dos letras ([entidadesNacimiento]).
  final String? entidad;
}

const Set<String> _particulas = {
  'DA', 'DAS', 'DE', 'DEL', 'DER', 'DI', 'DIE', 'DD', 'EL', 'LA', 'LOS', //
  'LAS', 'LE', 'LES', 'MAC', 'MC', 'VAN', 'VON', 'Y',
};
const Set<String> _nombresComunes = {'MARIA', 'MA', 'JOSE', 'J'};

/// Palabras altisonantes (Anexo 2 del instructivo de la CURP): la segunda
/// letra se cambia por X.
final Set<String> _altisonantesCurp = ('BACA BAKA BUEI BUEY CACA CACO CAGA '
        'CAGO CAKA CAKO COGE COGI COJA COJE COJI COJO COLA CULO FALO FETO GETA '
        'GUEI GUEY JETA JOTO KACA KACO KAGA KAGO KAKA KAKO KOGE KOGI KOJA KOJE '
        'KOJI KOJO KOLA KULO LILO LOCA LOCO LOKA LOKO MAME MAMO MEAR MEAS MEON '
        'MIAR MION MOCO MOKO MULA MULO NACA NACO PEDA PEDO PENE PIPI PITO POPO '
        'PUTA PUTO QULO RATA ROBA ROBE ROBO RUIN SENO TETA VACA VAGA VAGO VAKA '
        'VUEI VUEY WUEI WUEY')
    .split(' ')
    .toSet();

/// Palabras inconvenientes del SAT para el RFC: la última letra se cambia por X.
final Set<String> _altisonantesRfc = ('BUEI BUEY CACA CACO CAGA CAGO CAKA CAKO '
        'COGE COJA COJE COJI COJO CULO FETO GUEY JOTO KACA KACO KAGA KAGO KAKA '
        'KOGE KOJO KULO MAME MAMO MEAR MEAS MEON MION MOCO MULA PEDA PEDO PENE '
        'PUTA PUTO QULO RATA RUIN')
    .split(' ')
    .toSet();

const String _vocales = 'AEIOU';
const Map<String, String> _sinAcento = {
  'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U', //
  'À': 'A', 'È': 'E', 'Ì': 'I', 'Ò': 'O', 'Ù': 'U',
};

/// Mayúsculas, sin acentos ni diéresis (la Ñ se conserva), solo letras y
/// espacios simples.
String normalizar(String texto) {
  final mayus = texto.toUpperCase();
  final buffer = StringBuffer();
  for (final c in mayus.split('')) {
    buffer.write(_sinAcento[c] ?? c);
  }
  return buffer
      .toString()
      .replaceAll(RegExp(r'[^A-ZÑ ]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _palabraPrincipal(String texto) {
  final palabras =
      normalizar(texto).split(' ').where((p) => p.isNotEmpty).toList();
  if (palabras.isEmpty) return '';
  return palabras.firstWhere((p) => !_particulas.contains(p),
      orElse: () => palabras.first);
}

String _nombreUsado(String nombre, String? segundo) {
  final primero = _palabraPrincipal(nombre);
  final otro = segundo == null ? '' : _palabraPrincipal(segundo);
  return _nombresComunes.contains(primero) && otro.isNotEmpty ? otro : primero;
}

String _primeraVocalInterna(String p) {
  for (final c in p.substring(1).split('')) {
    if (_vocales.contains(c)) return c;
  }
  return 'X';
}

String _primeraConsonanteInterna(String p) {
  for (final c in p.substring(1).split('')) {
    if (!_vocales.contains(c)) return c == 'Ñ' ? 'X' : c;
  }
  return 'X';
}

String _sinEnie(String c) => c == 'Ñ' ? 'X' : c;

String? _aammdd(DateTime? f) => f == null
    ? null
    : '${(f.year % 100).toString().padLeft(2, '0')}'
        '${f.month.toString().padLeft(2, '0')}'
        '${f.day.toString().padLeft(2, '0')}';

bool _completos(DatosIdentidad d) =>
    _palabraPrincipal(d.nombre).isNotEmpty &&
    _palabraPrincipal(d.apellidoPaterno).isNotEmpty &&
    d.nacimiento != null;

/// Los 16 primeros caracteres de la CURP, o null si faltan datos o el sexo no
/// es H/M.
String? prefijoCurp(DatosIdentidad d) {
  final sexo = switch (d.sexo) {
    'MASCULINO' => 'H',
    'FEMENINO' => 'M',
    _ => null,
  };
  final fecha = _aammdd(d.nacimiento);
  if (!_completos(d) ||
      sexo == null ||
      fecha == null ||
      !entidadesNacimiento.any((e) => e.clave == d.entidad)) {
    return null;
  }
  final paterno = _palabraPrincipal(d.apellidoPaterno);
  final materno = _palabraPrincipal(d.apellidoMaterno);
  final nombre = _nombreUsado(d.nombre, d.segundoNombre);

  var letras = _sinEnie(paterno[0]) +
      _primeraVocalInterna(paterno) +
      (materno.isEmpty ? 'X' : _sinEnie(materno[0])) +
      _sinEnie(nombre[0]);
  if (_altisonantesCurp.contains(letras)) {
    letras = '${letras[0]}X${letras.substring(2)}';
  }
  final consonantes = _primeraConsonanteInterna(paterno) +
      (materno.isEmpty ? 'X' : _primeraConsonanteInterna(materno)) +
      _primeraConsonanteInterna(nombre);
  return '$letras$fecha$sexo${d.entidad}$consonantes';
}

const String _diccionarioCurp = '0123456789ABCDEFGHIJKLMNÑOPQRSTUVWXYZ';

/// Dígito verificador oficial (posición 18) a partir de los 17 primeros.
String? digitoVerificadorCurp(String primeros17) {
  if (primeros17.length != 17) return null;
  var suma = 0;
  for (var i = 0; i < 17; i++) {
    final valor = _diccionarioCurp.indexOf(primeros17[i]);
    if (valor < 0) return null;
    suma += valor * (18 - i);
  }
  return '${(10 - suma % 10) % 10}';
}

/// El diferenciador es un dígito si naciste antes de 2000 y una letra desde 2000.
bool diferenciadorValido(String diferenciador, DateTime? nacimiento) {
  if (nacimiento == null || !RegExp(r'^[0-9A-Z]$').hasMatch(diferenciador)) {
    return false;
  }
  return nacimiento.year < 2000
      ? RegExp(r'^[0-9]$').hasMatch(diferenciador)
      : RegExp(r'^[A-Z]$').hasMatch(diferenciador);
}

/// CURP completa con el diferenciador que escribe el usuario, o null.
String? curpCompleta(DatosIdentidad d, String diferenciador) {
  final prefijo = prefijoCurp(d);
  final dif = diferenciador.trim().toUpperCase();
  if (prefijo == null || !diferenciadorValido(dif, d.nacimiento)) return null;
  final digito = digitoVerificadorCurp('$prefijo$dif');
  return digito == null ? null : '$prefijo$dif$digito';
}

String _dos(String texto) =>
    texto.length >= 2 ? texto.substring(0, 2) : texto.padRight(2, 'X');

/// Las 10 primeras posiciones del RFC de persona física (4 letras + fecha).
String? prefijoRfc(DatosIdentidad d) {
  final fecha = _aammdd(d.nacimiento);
  if (!_completos(d) || fecha == null) return null;
  final paterno = _palabraPrincipal(d.apellidoPaterno);
  final materno = _palabraPrincipal(d.apellidoMaterno);
  final nombre = _nombreUsado(d.nombre, d.segundoNombre);

  String letras;
  if (materno.isEmpty) {
    letras = _dos(paterno) + _dos(nombre);
  } else if (paterno.length <= 2) {
    letras = paterno[0] + materno[0] + _dos(nombre);
  } else {
    letras =
        paterno[0] + _primeraVocalInterna(paterno) + materno[0] + nombre[0];
  }
  if (_altisonantesRfc.contains(letras)) {
    letras = '${letras.substring(0, 3)}X';
  }
  return '$letras$fecha';
}

/// Homoclave del RFC: 3 letras o dígitos.
bool homoclaveRfcValida(String homoclave) =>
    RegExp(r'^[A-Z0-9]{3}$').hasMatch(homoclave);
