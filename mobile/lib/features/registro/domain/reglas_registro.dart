/// Reglas del registro, idénticas a las del backend (DatosPersonalesDto,
/// LoginCredencialesDto e identidad congruente con la CURP). La pantalla
/// avisa antes de enviar; el backend vuelve a validar todo.
library;

const String _letras = 'a-zA-ZáéíóúÁÉÍÓÚüÜñÑ';
const String _mesDia = '(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])';
const String _entidades =
    '(AS|BC|BS|CC|CL|CM|CS|CH|DF|DG|GT|GR|HG|JC|MC|MN|MS|NT|NL|OC|PL|QT|QR|SP|SL|SR|TC|TS|TL|VZ|YN|ZS|NE)';

final RegExp patronNombre = RegExp('^[$_letras]+( [$_letras]+)*\$');
final RegExp patronCurp = RegExp(
  '^[A-Z]{4}[0-9]{2}$_mesDia[HM]$_entidades[B-DF-HJ-NP-TV-Z]{3}[A-Z0-9][0-9]\$',
);
final RegExp patronRfc = RegExp('^[A-ZÑ&]{3,4}[0-9]{2}$_mesDia[A-Z0-9]{3}\$');

/// Igual que el backend: el usuario no empieza, termina ni repite puntos; las
/// etiquetas del dominio no empiezan ni terminan en guion; el dominio de nivel
/// superior es solo de letras (2 a 24). El backend además verifica el dominio.
final RegExp patronCorreo = RegExp(
  r'^(?=.{6,100}$)(?=[^@]{1,64}@)[A-Za-z0-9_%+-]+(\.[A-Za-z0-9_%+-]+)*'
  r'@([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,24}$',
);
final RegExp patronUsuario = RegExp(r'^[A-Za-z0-9._-]{3,50}$');

const Map<String, String> _sinAcentoUsuario = {
  'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n', //
  'à': 'a', 'è': 'e', 'ì': 'i', 'ò': 'o', 'ù': 'u',
};

String _letrasUsuario(String texto) {
  final b = StringBuffer();
  for (final c in texto.toLowerCase().split('')) {
    b.write(_sinAcentoUsuario[c] ?? c);
  }
  final letras = b.toString().replaceAll(RegExp(r'[^a-z]'), '');
  return letras.length > 20 ? letras.substring(0, 20) : letras;
}

/// Usuario que se asigna: nombre.apellidopaterno (sin acentos, la ñ como n,
/// máximo 20 letras cada parte). Misma regla que el backend; si ya está
/// ocupado, el backend le agrega un número.
String usuarioBase(String nombre, String apellidoPaterno) {
  final n = _letrasUsuario(nombre);
  final a = _letrasUsuario(apellidoPaterno);
  return n.isEmpty || a.isEmpty ? '' : '$n.$a';
}
final RegExp patronTextoSeguro = RegExp(r'^[^<>\x00-\x1f\x7f]*$');

const String _diccionarioCurp = '0123456789ABCDEFGHIJKLMNÑOPQRSTUVWXYZ';

/// Nombres: uno por campo, sin espacios, de 2 a 62 letras.
const int nombreMin = 2;
const int nombreMax = 62;

/// Apellidos: de 3 a 60 caracteres (límite del apellido en el registro de
/// contribuyentes del SAT); admiten espacios ("De la Cruz").
const int apellidoMin = 3;
const int apellidoMax = 60;

/// Calle: hasta 60 caracteres.
const int calleMax = 60;

final RegExp patronNombreSimple = RegExp('^[$_letras]+\$');

bool nombreSimpleValido(String valor) {
  final v = valor.trim();
  return v.length >= nombreMin &&
      v.length <= nombreMax &&
      patronNombreSimple.hasMatch(v);
}

bool apellidoValido(String valor) {
  final v = valor.trim();
  return v.length >= apellidoMin &&
      v.length <= apellidoMax &&
      patronNombre.hasMatch(v);
}

/// Dígito verificador oficial de la CURP.
bool digitoCurpValido(String curp) {
  if (curp.length != 18) return false;
  var suma = 0;
  for (var i = 0; i < 17; i++) {
    final valor = _diccionarioCurp.indexOf(curp[i]);
    if (valor < 0) return false;
    suma += valor * (18 - i);
  }
  return curp[17] == '${(10 - suma % 10) % 10}';
}

String _aammdd(DateTime f) => '${(f.year % 100).toString().padLeft(2, '0')}'
    '${f.month.toString().padLeft(2, '0')}'
    '${f.day.toString().padLeft(2, '0')}';

enum ErrorCurp { formato, digito, fecha, sexo }

ErrorCurp? errorCurp(String curp, DateTime? nacimiento, String? sexo) {
  if (!patronCurp.hasMatch(curp)) return ErrorCurp.formato;
  if (!digitoCurpValido(curp)) return ErrorCurp.digito;
  if (nacimiento != null && curp.substring(4, 10) != _aammdd(nacimiento)) {
    return ErrorCurp.fecha;
  }
  final letra = curp[10];
  if ((sexo == 'MASCULINO' && letra != 'H') ||
      (sexo == 'FEMENINO' && letra != 'M')) {
    return ErrorCurp.sexo;
  }
  return null;
}

enum ErrorRfc { formato, generico, curp }

ErrorRfc? errorRfc(String rfc, String curp) {
  if (!patronRfc.hasMatch(rfc)) return ErrorRfc.formato;
  if (rfc.startsWith('XAXX') || rfc.startsWith('XEXX')) {
    return ErrorRfc.generico;
  }
  if (curp.length >= 10) {
    final inicio = rfc.length == 13 ? 4 : 3;
    if (rfc[0] != curp[0] ||
        rfc.substring(inicio, inicio + 6) != curp.substring(4, 10)) {
      return ErrorRfc.curp;
    }
  }
  return null;
}

/// Años cumplidos a [hoy].
int edad(DateTime nacimiento, DateTime hoy) {
  var anios = hoy.year - nacimiento.year;
  if (hoy.month < nacimiento.month ||
      (hoy.month == nacimiento.month && hoy.day < nacimiento.day)) {
    anios--;
  }
  return anios;
}

/// Misma política que el backend: 8 a 72, mayúscula, minúscula, número y
/// carácter especial, sin espacios.
bool passwordValida(String v) {
  return v.length >= 8 &&
      v.length <= 72 &&
      RegExp('[a-z]').hasMatch(v) &&
      RegExp('[A-Z]').hasMatch(v) &&
      RegExp('[0-9]').hasMatch(v) &&
      RegExp(r'[!-/:-@\[-`{-~]').hasMatch(v) &&
      !RegExp(r'[\s\x00-\x1f\x7f]').hasMatch(v);
}
