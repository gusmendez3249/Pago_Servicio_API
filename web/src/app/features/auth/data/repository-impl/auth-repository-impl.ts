import { Injectable, inject } from '@angular/core';
import { Result } from '../../../../core/http/result';
import { Credenciales, SegundoFactor, Sesion } from '../../domain/models/sesion';
import { AuthRepository } from '../../domain/repository/auth-repository';
import { AuthApi } from '../api/auth-api';
import { aLoginRequestDto, aSegundoFactor, aSesion } from '../dto/auth-dto';

@Injectable()
export class AuthRepositoryImpl extends AuthRepository {
  private readonly api = inject(AuthApi);

  async login(credenciales: Credenciales): Promise<Result<SegundoFactor>> {
    const resultado = await this.api.login(aLoginRequestDto(credenciales));
    return resultado.ok ? { ...resultado, data: aSegundoFactor(resultado.data) } : resultado;
  }

  async verificar(desafio: string, codigo: string): Promise<Result<Sesion>> {
    const resultado = await this.api.verificar({ desafio, codigo });
    return resultado.ok ? { ...resultado, data: aSesion(resultado.data) } : resultado;
  }

  logout(): Promise<Result<null>> {
    return this.api.logout();
  }
}
