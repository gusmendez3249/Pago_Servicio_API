import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { SessionStore } from '../../../../core/session/session-store';
import { RouterLink } from '@angular/router';
import { Banner } from '../../../../shared/ui/banner/banner';
import { Cabecera } from '../../../../shared/ui/cabecera/cabecera';
import { Icono } from '../../../../shared/ui/icono/icono';
import { CatalogoFiltros } from '../components/catalogo-filtros';
import { ServicioCard } from '../components/servicio-card';
import { CatalogoStore } from '../store/catalogo.store';
import { claveProducto, formatoMoneda } from '../../domain/models/producto-reglas';
import { CuentaCliente } from '../../../pago/domain/models/pago';
import { NumeroCuenta } from '../../../../shared/ui/numero-cuenta/numero-cuenta';
import { ObtenerCuentasUseCase } from '../../../pago/domain/use-cases/pago.use-cases';

@Component({
  selector: 'app-catalogo-page',
  imports: [Banner, Cabecera, CatalogoFiltros, Icono, NumeroCuenta, RouterLink, ServicioCard],
  templateUrl: './catalogo-page.html',
  styleUrl: './catalogo-page.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class CatalogoPage {
  protected readonly store = inject(CatalogoStore);
  protected readonly esqueletos = [1, 2, 3, 4, 5, 6, 7, 8];
  protected readonly clave = claveProducto;

  private readonly sesion = inject(SessionStore);
  /** "Hola, Ana" con el primer nombre del cliente; solo presentación. */
  protected readonly saludo = computed(() => {
    const nombre = this.sesion.nombreCliente()?.trim().split(/\s+/)[0];
    if (!nombre) return null;
    return `Hola, ${nombre.charAt(0).toLocaleUpperCase('es-MX')}${nombre.slice(1).toLocaleLowerCase('es-MX')}`;
  });

  private readonly obtenerCuentas = inject(ObtenerCuentasUseCase);
  private readonly cuentas = signal<CuentaCliente[] | 'cargando' | 'error'>('cargando');

  /** La cuenta, si tiene solo una: se muestra con el botón para ver el número completo. */
  protected readonly cuentaUnica = computed(() => {
    const c = this.cuentas();
    return Array.isArray(c) && c.length === 1 ? c[0] : null;
  });

  /** Saldo con el que cuenta: el de su cuenta o la suma si tiene varias. */
  protected readonly saldo = computed<{ estado: 'cargando' | 'error' | 'listo'; total: string; detalle: string }>(() => {
    const c = this.cuentas();
    if (c === 'cargando' || c === 'error') return { estado: c, total: '', detalle: '' };
    const total = c.reduce((suma, cuenta) => suma + cuenta.saldo, 0);
    const detalle =
      c.length === 0 ? 'Aún no tienes cuentas activas' : c.length === 1 ? `Cuenta ${c[0].numCuentaEnmascarada}` : `En ${c.length} cuentas`;
    return { estado: 'listo', total: formatoMoneda(total), detalle };
  });

  constructor() {
    void this.store.cargar();
    void this.cargarSaldo();
  }

  protected async cargarSaldo(): Promise<void> {
    this.cuentas.set('cargando');
    const salida = await this.obtenerCuentas.ejecutar();
    this.cuentas.set(salida.tipo === 'cuentas' ? salida.cuentas : 'error');
  }
}
