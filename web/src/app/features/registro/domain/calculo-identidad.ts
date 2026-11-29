/**
 * Cálculo de la parte de la CURP y del RFC que sale de los datos de la persona (Instructivo Normativo de la CURP de
 * RENAPO y reglas del SAT para personas físicas). El usuario solo agrega lo que lo hace único:
 *  - CURP: el carácter diferenciador (posición 17). El dígito verificador (18) se calcula.
 *  - RFC: la homoclave de 3 caracteres.
 */

/** Entidades federativas con su clave de dos letras en la CURP. */
export const ENTIDADES_NACIMIENTO: readonly { clave: string; nombre: string }[] = [
  { clave: 'AS', nombre: 'Aguascalientes' },
  { clave: 'BC', nombre: 'Baja California' },
  { clave: 'BS', nombre: 'Baja California Sur' },
  { clave: 'CC', nombre: 'Campeche' },
  { clave: 'CL', nombre: 'Coahuila' },
  { clave: 'CM', nombre: 'Colima' },
  { clave: 'CS', nombre: 'Chiapas' },
  { clave: 'CH', nombre: 'Chihuahua' },
  { clave: 'DF', nombre: 'Ciudad de México' },
  { clave: 'DG', nombre: 'Durango' },
  { clave: 'GT', nombre: 'Guanajuato' },
  { clave: 'GR', nombre: 'Guerrero' },
  { clave: 'HG', nombre: 'Hidalgo' },
  { clave: 'JC', nombre: 'Jalisco' },
  { clave: 'MC', nombre: 'Estado de México' },
  { clave: 'MN', nombre: 'Michoacán' },
  { clave: 'MS', nombre: 'Morelos' },
  { clave: 'NT', nombre: 'Nayarit' },
  { clave: 'NL', nombre: 'Nuevo León' },
  { clave: 'OC', nombre: 'Oaxaca' },
  { clave: 'PL', nombre: 'Puebla' },
  { clave: 'QT', nombre: 'Querétaro' },
  { clave: 'QR', nombre: 'Quintana Roo' },
  { clave: 'SP', nombre: 'San Luis Potosí' },
  { clave: 'SL', nombre: 'Sinaloa' },
  { clave: 'SR', nombre: 'Sonora' },
  { clave: 'TC', nombre: 'Tabasco' },
  { clave: 'TS', nombre: 'Tamaulipas' },
  { clave: 'TL', nombre: 'Tlaxcala' },
  { clave: 'VZ', nombre: 'Veracruz' },
  { clave: 'YN', nombre: 'Yucatán' },
  { clave: 'ZS', nombre: 'Zacatecas' },
  { clave: 'NE', nombre: 'Nací en el extranjero' },
];

export interface DatosIdentidad {
  nombre: string;
  segundoNombre?: string;
  apellidoPaterno: string;
  apellidoMaterno: string;
  /** 'yyyy-mm-dd' */
  fechaNacimiento: string;
  /** 'MASCULINO' | 'FEMENINO' (con 'OTRO' la CURP se escribe completa) */
  sexo: string;
  /** Clave de dos letras (ENTIDADES_NACIMIENTO). */
  entidad: string;
}

/** Preposiciones, conjunciones y contracciones que no se toman en cuenta en nombres y apellidos compuestos. */
const PARTICULAS = new Set(['DA', 'DAS', 'DE', 'DEL', 'DER', 'DI', 'DIE', 'DD', 'EL', 'LA', 'LOS', 'LAS', 'LE', 'LES', 'MAC', 'MC', 'VAN', 'VON', 'Y']);
/** Nombres muy comunes que se omiten cuando hay un segundo nombre. */
const NOMBRES_COMUNES = new Set(['MARIA', 'MA', 'JOSE', 'J']);

/** Palabras altisonantes (Anexo 2 del instructivo de la CURP): la segunda letra se cambia por X. */
const ALTISONANTES_CURP = new Set(
  ('BACA BAKA BUEI BUEY CACA CACO CAGA CAGO CAKA CAKO COGE COGI COJA COJE COJI COJO COLA CULO FALO FETO GETA GUEI ' +
    'GUEY JETA JOTO KACA KACO KAGA KAGO KAKA KAKO KOGE KOGI KOJA KOJE KOJI KOJO KOLA KULO LILO LOCA LOCO LOKA LOKO ' +
    'MAME MAMO MEAR MEAS MEON MIAR MION MOCO MOKO MULA MULO NACA NACO PEDA PEDO PENE PIPI PITO POPO PUTA PUTO QULO ' +
    'RATA ROBA ROBE ROBO RUIN SENO TETA VACA VAGA VAGO VAKA VUEI VUEY WUEI WUEY').split(' '),
);
/** Palabras inconvenientes del SAT para el RFC: la última letra se cambia por X. */
const ALTISONANTES_RFC = new Set(
  ('BUEI BUEY CACA CACO CAGA CAGO CAKA CAKO COGE COJA COJE COJI COJO CULO FETO GUEY JOTO KACA KACO KAGA KAGO KAKA ' +
    'KOGE KOJO KULO MAME MAMO MEAR MEAS MEON MION MOCO MULA PEDA PEDO PENE PUTA PUTO QULO RATA RUIN').split(' '),
);

const VOCALES = 'AEIOU';

/** Mayúsculas, sin acentos ni diéresis (la Ñ se conserva), solo letras y espacios simples. */
export function normalizar(texto: string): string {
  return texto
    .toUpperCase()
    .replace(/Ñ/g, '\u0001')
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/\u0001/g, 'Ñ')
    .replace(/[^A-ZÑ ]/g, '')
    .replace(/\s+/g, ' ')
    .trim();
}

/** Primera palabra que no es partícula ("DE LA CRUZ" → "CRUZ"). */
function palabraPrincipal(texto: string): string {
  const palabras = normalizar(texto).split(' ').filter(Boolean);
  return palabras.find((p) => !PARTICULAS.has(p)) ?? palabras[0] ?? '';
}

/** Nombre que se usa: si el primero es MARÍA o JOSÉ y hay segundo nombre, se usa el segundo. */
function nombreUsado(nombre: string, segundo?: string): string {
  const primero = palabraPrincipal(nombre);
  const otro = segundo ? palabraPrincipal(segundo) : '';
  return NOMBRES_COMUNES.has(primero) && otro ? otro : primero;
}

const primeraVocalInterna = (p: string) => [...p.slice(1)].find((c) => VOCALES.includes(c)) ?? 'X';
const primeraConsonanteInterna = (p: string) => {
  const c = [...p.slice(1)].find((l) => !VOCALES.includes(l));
  return c === undefined || c === 'Ñ' ? 'X' : c;
};
const sinEnie = (c: string) => (c === 'Ñ' ? 'X' : c);

function aammdd(fecha: string): string | null {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(fecha);
  return m ? m[1].slice(2) + m[2] + m[3] : null;
}

/** ¿Hay datos suficientes para calcular? */
function completos(d: DatosIdentidad): boolean {
  return !!(palabraPrincipal(d.nombre) && palabraPrincipal(d.apellidoPaterno) && aammdd(d.fechaNacimiento));
}

/**
 * Los 16 primeros caracteres de la CURP, o null si faltan datos o el sexo no es H/M.
 * 1-4 letras, 5-10 fecha, 11 sexo, 12-13 entidad, 14-16 consonantes internas.
 */
export function prefijoCurp(d: DatosIdentidad): string | null {
  const sexo = d.sexo === 'MASCULINO' ? 'H' : d.sexo === 'FEMENINO' ? 'M' : null;
  const fecha = aammdd(d.fechaNacimiento);
  if (!completos(d) || !sexo || !fecha || !ENTIDADES_NACIMIENTO.some((e) => e.clave === d.entidad)) return null;
  const paterno = palabraPrincipal(d.apellidoPaterno);
  const materno = palabraPrincipal(d.apellidoMaterno);
  const nombre = nombreUsado(d.nombre, d.segundoNombre);

  let letras = sinEnie(paterno[0]) + primeraVocalInterna(paterno) + (materno ? sinEnie(materno[0]) : 'X') + sinEnie(nombre[0]);
  if (ALTISONANTES_CURP.has(letras)) letras = letras[0] + 'X' + letras.slice(2);

  const consonantes =
    primeraConsonanteInterna(paterno) + (materno ? primeraConsonanteInterna(materno) : 'X') + primeraConsonanteInterna(nombre);
  return letras + fecha + sexo + d.entidad + consonantes;
}

const DICCIONARIO_CURP = '0123456789ABCDEFGHIJKLMNÑOPQRSTUVWXYZ';

/** Dígito verificador oficial (posición 18) a partir de los 17 primeros caracteres. */
export function digitoVerificadorCurp(primeros17: string): string | null {
  if (primeros17.length !== 17) return null;
  let suma = 0;
  for (let i = 0; i < 17; i++) {
    const valor = DICCIONARIO_CURP.indexOf(primeros17[i]);
    if (valor < 0) return null;
    suma += valor * (18 - i);
  }
  return String((10 - (suma % 10)) % 10);
}

/** El diferenciador es un dígito si naciste antes de 2000 y una letra desde 2000. */
export function diferenciadorValido(diferenciador: string, fechaNacimiento: string): boolean {
  const anio = Number(fechaNacimiento.slice(0, 4));
  if (!/^[0-9A-Z]$/.test(diferenciador) || !anio) return false;
  return anio < 2000 ? /^[0-9]$/.test(diferenciador) : /^[A-Z]$/.test(diferenciador);
}

/** CURP completa con el diferenciador que escribe el usuario, o null si no se puede armar. */
export function curpCompleta(d: DatosIdentidad, diferenciador: string): string | null {
  const prefijo = prefijoCurp(d);
  const dif = diferenciador.trim().toUpperCase();
  if (!prefijo || !diferenciadorValido(dif, d.fechaNacimiento)) return null;
  const digito = digitoVerificadorCurp(prefijo + dif);
  return digito === null ? null : prefijo + dif + digito;
}

/**
 * Las 10 primeras posiciones del RFC de persona física (4 letras + fecha), o null si faltan datos.
 * Con apellido paterno de 1 o 2 letras se usan: inicial del paterno, del materno y las dos primeras del nombre.
 */
export function prefijoRfc(d: DatosIdentidad): string | null {
  const fecha = aammdd(d.fechaNacimiento);
  if (!completos(d) || !fecha) return null;
  const paterno = palabraPrincipal(d.apellidoPaterno);
  const materno = palabraPrincipal(d.apellidoMaterno);
  const nombre = nombreUsado(d.nombre, d.segundoNombre);

  let letras: string;
  if (!materno) {
    letras = paterno.slice(0, 2).padEnd(2, 'X') + nombre.slice(0, 2).padEnd(2, 'X');
  } else if (paterno.length <= 2) {
    letras = paterno[0] + materno[0] + nombre.slice(0, 2).padEnd(2, 'X');
  } else {
    letras = paterno[0] + primeraVocalInterna(paterno) + materno[0] + nombre[0];
  }
  if (ALTISONANTES_RFC.has(letras)) letras = letras.slice(0, 3) + 'X';
  return letras + fecha;
}

/** Homoclave del RFC: 3 letras o dígitos. */
export function homoclaveRfcValida(homoclave: string): boolean {
  return /^[A-Z0-9]{3}$/.test(homoclave);
}
