import { Injectable, inject, signal } from '@angular/core';
import { mensajeGenerico } from '../../../../core/error/mensajes-error';
import { Failure } from '../../../../core/http/result';
import { Credenciales, SegundoFactor } from '../../domain/models/sesion';
import { LoginUseCase } from '../../domain/use-cases/login.use-case';
import { LogoutUseCase } from '../../domain/use-cases/logout.use-case';

export type EstadoLogin = 'inactivo' | 'cargando' | 'codigo' | 'verificando' | 'exito' | 'error';

interface DetalleMotivo {
  motivo?: string;
  intentosRestantes?: number;
}

const detalle = (falla: Failure): DetalleMotivo => (falla.detalle as DetalleMotivo | undefined) ?? {};

export function mensajeLogin(falla: Failure): string {
  switch (falla.tipo) {
    case 'no-autenticado':
      return 'Usuario o contraseña incorrectos.';
    case 'prohibido':
      return 'Tu cuenta está inactiva. Comunícate con tu ejecutivo para reactivarla.';
    case 'bloqueado':
      return 'Tu cuenta está bloqueada. Comunícate con tu ejecutivo para desbloquearla.';
    default:
      return mensajeGenerico(falla);
  }
}

/** Mensaje del segundo paso; nunca el texto del servidor. */
export function mensajeCodigo(falla: Failure): string {
  const { motivo, intentosRestantes } = detalle(falla);
  if (motivo === 'CODIGO_INCORRECTO') {
    return intentosRestantes === 1
      ? 'El código no es correcto. Te queda 1 intento.'
      : `El código no es correcto. Te quedan ${intentosRestantes ?? 'pocos'} intentos.`;
  }
  if (motivo === 'DESAFIO_VENCIDO') {
    return 'El tiempo para escribir el código terminó. Escribe tu contraseña de nuevo.';
  }
  return mensajeGenerico(falla);
}

/** Texto amigable por campo: el detalle que envía el backend nunca se muestra en pantalla. */
const MENSAJE_CAMPO: Record<string, string> = {
  username: 'Revisa tu usuario.',
  password: 'Revisa tu contraseña.',
};

@Injectable({ providedIn: 'root' })
export class AuthStore {
  private readonly login = inject(LoginUseCase);
  private readonly logout = inject(LogoutUseCase);

  readonly estado = signal<EstadoLogin>('inactivo');
  readonly mensajeError = signal<string | null>(null);
  readonly erroresCampo = signal<Record<string, string>>({});
  /** Segundo paso pendiente (contraseña ya validada). */
  readonly segundoFactor = signal<SegundoFactor | null>(null);

  /** Primer paso. Devuelve true si la contraseña fue correcta y ahora se pide el código. */
  async iniciarSesion(credenciales: Credenciales): Promise<boolean> {
    this.estado.set('cargando');
    this.mensajeError.set(null);
    this.erroresCampo.set({});

    const resultado = await this.login.ejecutar(credenciales);
    if (resultado.ok) {
      this.segundoFactor.set(resultado.data);
      this.estado.set('codigo');
      return true;
    }

    this.estado.set('error');
    this.mensajeError.set(mensajeLogin(resultado));
    if (resultado.tipo === 'validacion' && resultado.campos?.length) {
      this.erroresCampo.set(
        Object.fromEntries(
          resultado.campos.filter((c) => c.campo in MENSAJE_CAMPO).map((c) => [c.campo, MENSAJE_CAMPO[c.campo]]),
        ),
      );
    }
    return false;
  }

  /** Segundo paso. Devuelve true si el código fue correcto y la sesión ya empezó. */
  async verificarCodigo(codigo: string): Promise<boolean> {
    const pendiente = this.segundoFactor();
    if (!pendiente || this.estado() === 'verificando') return false;
    this.estado.set('verificando');
    this.mensajeError.set(null);

    const resultado = await this.login.verificar(pendiente.desafio, codigo);
    if (resultado.ok) {
      this.segundoFactor.set(null);
      this.estado.set('exito');
      return true;
    }
    this.mensajeError.set(mensajeCodigo(resultado));
    if (detalle(resultado).motivo === 'DESAFIO_VENCIDO') {
      this.segundoFactor.set(null);
      this.estado.set('error');
    } else {
      this.estado.set('codigo');
    }
    return false;
  }

  /** Regresa al paso de la contraseña. */
  volverAContrasena(): void {
    this.segundoFactor.set(null);
    this.reiniciar();
  }

  limpiarErrorCampo(campo: string): void {
    if (!(campo in this.erroresCampo())) return;
    const { [campo]: _omitido, ...resto } = this.erroresCampo();
    this.erroresCampo.set(resto);
  }

  async cerrarSesion(): Promise<void> {
    await this.logout.ejecutar();
    this.segundoFactor.set(null);
    this.reiniciar();
  }

  reiniciar(): void {
    this.estado.set('inactivo');
    this.mensajeError.set(null);
    this.erroresCampo.set({});
  }
}
