import { Rol } from '../../../../core/session/session-store';

export type { Rol };

export interface Credenciales {
  username: string;
  password: string;
}

export interface Sesion {
  username: string;
  nombreCliente: string;
  token: string;
  rol: Rol;
  expiraEnMinutos: number;
}

/** Datos para dar de alta la app autenticadora (solo la primera vez). */
export interface AltaAutenticador {
  /** QR en PNG como data URI. */
  qr: string;
  /** Clave para escribirla a mano si no se puede escanear. */
  secreto: string;
  /** otpauth:// (abre la app autenticadora en el teléfono). */
  uriAlta: string;
}

/** Segundo paso del inicio de sesión: la contraseña fue correcta y falta el código de 6 dígitos. */
export interface SegundoFactor {
  desafio: string;
  expiraEnSegundos: number;
  /** Presente solo si el usuario aún no tiene app autenticadora. */
  alta: AltaAutenticador | null;
}
