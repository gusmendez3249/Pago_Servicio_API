import { Injectable, inject } from '@angular/core';
import { ApiClient } from '../../../core/http/api-client';
import { Result } from '../../../core/http/result';

export interface Nacionalidad {
  id: number;
  nombre: string;
}

export interface SolicitudRegistro {
  bandera: 1;
  datosPersonales: {
    nombre: string;
    segundoNombre?: string;
    tercerNombre?: string;
    apellidoPaterno: string;
    apellidoMaterno: string;
    fechaNacimiento: string;
    curp: string;
    rfc: string;
    sexo: string;
    nacionalidad: string;
    estadoCivil: string;
  };
  datosContacto: { correo: string; telefonoMovil: number };
  domicilio: {
    calle: string;
    numeroExterior: string;
    numeroInterior?: string;
    colonia: string;
    municipio: string;
    estado: string;
    codigoPostal: string;
    pais: string;
  };
  informacionLaboral: { ocupacion: string; empresa: string; rangoIngreso: string };
  /** El usuario lo genera el backend a partir del nombre. */
  loginCredenciales: { password: string };
}

/** Estado, municipio y colonias de un código postal (catálogo SEPOMEX). */
export interface CodigoPostal {
  codigoPostal: string;
  estado: string;
  municipio: string;
  colonias: string[];
}

/** Rango de ingreso mensual del catálogo. */
export interface RangoIngreso {
  codigo: string;
  etiqueta: string;
}

export interface CuentaCreada {
  nombreCompleto: string;
  username: string;
  numeroCuenta: string;
  saldoInicial: number;
}

/**
 * Los catálogos se piden al abrir el registro, que puede ser justo cuando el servidor (plan gratuito de Render) despierta:
 * eso tarda hasta un minuto, así que se espera más que en el resto de las peticiones.
 */
export const ESPERA_CATALOGO_MS = 70_000;

/** Registro público de clientes (bandera 1) y catálogo de nacionalidades. */
@Injectable({ providedIn: 'root' })
export class RegistroApi {
  private readonly api = inject(ApiClient);

  nacionalidades(): Promise<Result<Nacionalidad[]>> {
    return this.api.get<Nacionalidad[]>('/api/v1/cat/nacionalidades', { timeoutMs: ESPERA_CATALOGO_MS });
  }

  ocupaciones(): Promise<Result<string[]>> {
    return this.api.get<string[]>('/api/v1/cat/ocupaciones', { timeoutMs: ESPERA_CATALOGO_MS });
  }

  /** ¿El correo está libre? Por POST para que no quede en la URL; tiene límite por IP en el servidor. */
  correoDisponible(correo: string): Promise<Result<{ disponible: boolean }>> {
    return this.api.post<{ disponible: boolean }>('/api/v1/registro/correo-disponible', { correo }, { timeoutMs: 15_000 });
  }

  rangosIngreso(): Promise<Result<RangoIngreso[]>> {
    return this.api.get<RangoIngreso[]>('/api/v1/cat/rangos-ingreso', { timeoutMs: ESPERA_CATALOGO_MS });
  }

  codigoPostal(cp: string): Promise<Result<CodigoPostal>> {
    return this.api.get<CodigoPostal>(`/api/v1/cp/${encodeURIComponent(cp)}`, { timeoutMs: 10_000 });
  }

  registrar(solicitud: SolicitudRegistro): Promise<Result<CuentaCreada>> {
    return this.api.post<CuentaCreada>('/api/v1/layaway/cliente', solicitud, { timeoutMs: 30_000 });
  }
}
