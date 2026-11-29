import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import { RouterLink, RouterLinkActive } from '@angular/router';
import { SessionStore } from '../../../core/session/session-store';
import { Icono } from '../icono/icono';
import { Logotipo } from '../logotipo/logotipo';

/**
 * Navegación principal: Inicio, Mis pagos y Cuenta (cliente) o Recargas (administrador). Desde 600 px va en la cabecera (el nombre del cliente
 * lleva a Cuenta); por debajo, en una barra inferior. Cerrar sesión vive en la pantalla Cuenta.
 */
/** Tocar el enlace de la sección en la que ya estás sube al inicio de la página (el router no navega a la misma URL). */
export function subirSiEsLaMismaPagina(evento: Event): void {
  const enlace = (evento.target as Element | null)?.closest?.('a[href]') as HTMLAnchorElement | null;
  if (!enlace || new URL(enlace.href).pathname !== window.location.pathname) return;
  const reducir = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches ?? false;
  window.scrollTo({ top: 0, behavior: reducir ? 'auto' : 'smooth' });
}

@Component({
  host: { '(click)': 'alTocar($event)' },
  selector: 'app-cabecera',
  imports: [Icono, Logotipo, RouterLink, RouterLinkActive],
  templateUrl: './cabecera.html',
  styleUrl: './cabecera.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class Cabecera {
  protected alTocar(evento: Event): void {
    subirSiEsLaMismaPagina(evento);
  }

  protected readonly sesion = inject(SessionStore);
  /** El administrador (EJECUTIVO) solo ve su panel de recargas. */
  protected readonly esAdmin = computed(() => this.sesion.rol() === 'EJECUTIVO');
}
