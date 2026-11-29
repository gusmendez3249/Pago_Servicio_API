import { Rol } from '../../../../core/session/session-store';
import { Credenciales, SegundoFactor, Sesion } from '../../domain/models/sesion';

export interface LoginRequestDto {
  bandera: 1;
  username: string;
  password: string;
}

export interface SegundoFactorDto {
  tipo: 'AUTENTICADOR' | 'ALTA_AUTENTICADOR';
  desafio: string;
  expiraEnSegundos: number;
  qr?: string | null;
  secreto?: string | null;
  uriAlta?: string | null;
}

export interface LoginResponseDto {
  username: string;
  nombreCliente?: string | null;
  isLoggedIn: boolean;
  token?: string | null;
  tipoToken?: string | null;
  expiraEnMinutos?: number | null;
  rol: Rol;
  segundoFactor?: SegundoFactorDto | null;
}

export interface VerificacionRequestDto {
  desafio: string;
  codigo: string;
}

export function aLoginRequestDto(c: Credenciales): LoginRequestDto {
  return { bandera: 1, username: c.username, password: c.password };
}

export function aSegundoFactor(dto: LoginResponseDto): SegundoFactor {
  const f = dto.segundoFactor;
  if (!f) throw new Error('Respuesta de login sin segundo factor');
  const alta =
    f.tipo === 'ALTA_AUTENTICADOR' && f.qr && f.secreto && f.uriAlta
      ? { qr: f.qr, secreto: f.secreto, uriAlta: f.uriAlta }
      : null;
  return { desafio: f.desafio, expiraEnSegundos: f.expiraEnSegundos, alta };
}

export function aSesion(dto: LoginResponseDto): Sesion {
  return {
    username: dto.username,
    nombreCliente: dto.nombreCliente ?? dto.username,
    token: dto.token ?? '',
    rol: dto.rol,
    expiraEnMinutos: dto.expiraEnMinutos ?? 5,
  };
}
