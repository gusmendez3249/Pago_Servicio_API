/**
 * Reglas del registro, idénticas a las del backend (DatosPersonalesDto, LoginCredencialesDto, @IdentidadCongruente):
 * la pantalla avisa antes de enviar. El backend vuelve a validar todo.
 */

const LETRAS = 'a-zA-ZáéíóúÁÉÍÓÚüÜñÑ';
export const PATRON_NOMBRE = new RegExp(`^[${LETRAS}]+( [${LETRAS}]+)*$`);
const MES_DIA = '(0[1-9]|1[0-2])(0[1-9]|[12][0-9]|3[01])';
const ENTIDADES = '(AS|BC|BS|CC|CL|CM|CS|CH|DF|DG|GT|GR|HG|JC|MC|MN|MS|NT|NL|OC|PL|QT|QR|SP|SL|SR|TC|TS|TL|VZ|YN|ZS|NE)';
export const PATRON_CURP = new RegExp(`^[A-Z]{4}[0-9]{2}${MES_DIA}[HM]${ENTIDADES}[B-DF-HJ-NP-TV-Z]{3}[A-Z0-9][0-9]$`);
export const PATRON_RFC = new RegExp(`^[A-ZÑ&]{3,4}[0-9]{2}${MES_DIA}[A-Z0-9]{3}$`);
/**
 * Igual que el backend: el usuario no empieza, termina ni repite puntos; las etiquetas del dominio no empiezan ni
 * terminan en guion; el dominio de nivel superior es solo de letras (2 a 24). El backend además verifica el dominio en DNS.
 */
export const PATRON_CORREO =
  /^(?=.{6,100}$)(?=[^@]{1,64}@)[A-Za-z0-9_%+-]+(\.[A-Za-z0-9_%+-]+)*@([A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,24}$/;
export const PATRON_USUARIO = /^[A-Za-z0-9._-]{3,50}$/;

/** Solo letras a-z: sin acentos, la ñ como n y sin espacios ni signos. */
function letrasUsuario(texto: string): string {
  return texto
    .toLowerCase()
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/[^a-z]/g, '')
    .slice(0, 20);
}

/**
 * Usuario que se le asigna a la persona: nombre.apellidopaterno (sin acentos, máximo 20 letras cada parte).
 * Es la misma regla del backend; si ya está ocupado, el backend le agrega un número.
 */
export function usuarioBase(nombre: string, apellidoPaterno: string): string {
  const n = letrasUsuario(nombre);
  const a = letrasUsuario(apellidoPaterno);
  return n && a ? `${n}.${a}` : '';
}
export const PATRON_TEXTO_SEGURO = /^[^<>\u0000-\u001f\u007f]*$/;

const DICCIONARIO_CURP = '0123456789ABCDEFGHIJKLMNÑOPQRSTUVWXYZ';

/** Nombres: de 2 a 62 caracteres. */
export const NOMBRE_MIN = 2;
export const NOMBRE_MAX = 62;
/** Apellidos: de 3 a 60 caracteres (límite del apellido en el registro de contribuyentes del SAT). */
export const APELLIDO_MIN = 3;
export const APELLIDO_MAX = 60;
/** Calle: hasta 60 caracteres. */
export const CALLE_MAX = 60;

/** Un solo nombre por campo: letras sin espacios, de 2 a 62. */
export const PATRON_NOMBRE_SIMPLE = new RegExp(`^[${LETRAS}]+$`);

export function nombreSimpleValido(valor: string): boolean {
  const v = valor.trim();
  return v.length >= NOMBRE_MIN && v.length <= NOMBRE_MAX && PATRON_NOMBRE_SIMPLE.test(v);
}

export function nombreValido(valor: string, minimo = NOMBRE_MIN, maximo = NOMBRE_MAX): boolean {
  const v = valor.trim();
  return v.length >= minimo && v.length <= maximo && PATRON_NOMBRE.test(v);
}

/** Dígito verificador oficial de la CURP. */
export function digitoCurpValido(curp: string): boolean {
  if (curp.length !== 18) return false;
  let suma = 0;
  for (let i = 0; i < 17; i++) {
    const valor = DICCIONARIO_CURP.indexOf(curp[i]);
    if (valor < 0) return false;
    suma += valor * (18 - i);
  }
  return curp[17] === String((10 - (suma % 10)) % 10);
}

/** yyMMdd de una fecha 'yyyy-mm-dd'. */
function yymmdd(fecha: string): string {
  return fecha.slice(2, 4) + fecha.slice(5, 7) + fecha.slice(8, 10);
}

export type ErrorCurp = 'formato' | 'digito' | 'fecha' | 'sexo' | null;

export function errorCurp(curp: string, fechaNacimiento: string, sexo: string): ErrorCurp {
  if (!PATRON_CURP.test(curp)) return 'formato';
  if (!digitoCurpValido(curp)) return 'digito';
  if (fechaNacimiento && curp.slice(4, 10) !== yymmdd(fechaNacimiento)) return 'fecha';
  const letra = curp[10];
  if ((sexo === 'MASCULINO' && letra !== 'H') || (sexo === 'FEMENINO' && letra !== 'M')) return 'sexo';
  return null;
}

export type ErrorRfc = 'formato' | 'generico' | 'curp' | null;

export function errorRfc(rfc: string, curp: string): ErrorRfc {
  if (!PATRON_RFC.test(rfc)) return 'formato';
  if (rfc.startsWith('XAXX') || rfc.startsWith('XEXX')) return 'generico';
  if (curp.length >= 10) {
    const inicio = rfc.length === 13 ? 4 : 3;
    if (rfc[0] !== curp[0] || rfc.slice(inicio, inicio + 6) !== curp.slice(4, 10)) return 'curp';
  }
  return null;
}

/** Edad cumplida a hoy; null si la fecha no es válida. */
export function edad(fechaNacimiento: string, hoy = new Date()): number | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(fechaNacimiento);
  if (!m) return null;
  const [a, mes, d] = [Number(m[1]), Number(m[2]), Number(m[3])];
  const fecha = new Date(a, mes - 1, d);
  if (fecha.getMonth() !== mes - 1 || fecha.getDate() !== d) return null;
  let anios = hoy.getFullYear() - a;
  if (hoy.getMonth() < mes - 1 || (hoy.getMonth() === mes - 1 && hoy.getDate() < d)) anios--;
  return anios;
}

/** Misma política que el backend: 8 a 72, mayúscula, minúscula, número y carácter especial, sin espacios. */
export function passwordValida(valor: string): boolean {
  return (
    valor.length >= 8 &&
    valor.length <= 72 &&
    /[a-z]/.test(valor) &&
    /[A-Z]/.test(valor) &&
    /\d/.test(valor) &&
    /[!-/:-@[-`{-~]/.test(valor) &&
    !/[\s\u0000-\u001f\u007f]/.test(valor)
  );
}
