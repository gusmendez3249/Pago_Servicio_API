import { Injectable, inject } from '@angular/core';
import { Result } from '../../../../core/http/result';
import { SessionStore } from '../../../../core/session/session-store';
import { Credenciales, SegundoFactor, Sesion } from '../models/sesion';
import { AuthRepository } from '../repository/auth-repository';

@Injectable({ providedIn: 'root' })
export class LoginUseCase {
  private readonly repositorio = inject(AuthRepository);
  private readonly sesion = inject(SessionStore);

  /** Primer paso: valida la contraseña; la sesión todavía no empieza. */
  ejecutar(credenciales: Credenciales): Promise<Result<SegundoFactor>> {
    return this.repositorio.login(credenciales);
  }

  /** Segundo paso: con el código correcto se inicia la sesión. */
  async verificar(desafio: string, codigo: string): Promise<Result<Sesion>> {
    const resultado = await this.repositorio.verificar(desafio, codigo);
    if (resultado.ok) {
      const { token, username, nombreCliente, rol } = resultado.data;
      this.sesion.iniciar({ token, username, nombreCliente, rol });
    }
    return resultado;
  }
}
