import { Injectable, inject } from '@angular/core';
import { ApiClient } from '../../../../core/http/api-client';
import { Result } from '../../../../core/http/result';
import { LoginRequestDto, LoginResponseDto, VerificacionRequestDto } from '../dto/auth-dto';

@Injectable({ providedIn: 'root' })
export class AuthApi {
  private readonly api = inject(ApiClient);

  /** Primer paso: usuario y contraseña. Devuelve el desafío del segundo factor. */
  login(cuerpo: LoginRequestDto): Promise<Result<LoginResponseDto>> {
    return this.api.post<LoginResponseDto>('/api/v1/auth/login', cuerpo);
  }

  /** Segundo paso: desafío + código de la app autenticadora. Devuelve la sesión. */
  verificar(cuerpo: VerificacionRequestDto): Promise<Result<LoginResponseDto>> {
    return this.api.post<LoginResponseDto>('/api/v1/auth/login/verificar', cuerpo);
  }

  /** El token lo agrega el interceptor; no lleva cuerpo. */
  logout(): Promise<Result<null>> {
    return this.api.post<null>('/api/v1/auth/logout');
  }
}
