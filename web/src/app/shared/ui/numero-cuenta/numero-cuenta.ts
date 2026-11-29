import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, input, signal } from '@angular/core';
import { Icono } from '../icono/icono';

/** Número de cuenta en grupos de 4 para leerlo y dictarlo sin errores ("7202 6943 8052"). */
export function agruparCuenta(numero: string): string {
  return numero.replace(/\s+/g, '').replace(/(.{4})(?=.)/g, '$1 ');
}

/** Cuánto tiempo queda visible el número completo antes de ocultarse solo. */
export const VISIBLE_MS = 30_000;

/**
 * Número de cuenta enmascarado por omisión, con un botón para verlo completo (y copiarlo). Se vuelve a ocultar solo a
 * los 30 segundos o al volver a tocar el botón. Funciona sobre la franja negra y sobre fondo claro.
 */
@Component({
  selector: 'app-numero-cuenta',
  imports: [Icono],
  changeDetection: ChangeDetectionStrategy.OnPush,
  styleUrl: './numero-cuenta.scss',
  template: `
    <span class="numero-cuenta">
      @if (prefijo()) {
        <span>{{ prefijo() }}&nbsp;</span>
      }
      <span class="cifra numero-cuenta__valor" data-prueba="numero-cuenta" aria-live="polite">{{ visible() ? agrupado() : enmascarado() }}</span>
      <button
        type="button"
        class="numero-cuenta__boton"
        [attr.aria-pressed]="visible()"
        [attr.aria-label]="visible() ? 'Ocultar número de cuenta' : 'Mostrar número de cuenta completo'"
        [attr.title]="visible() ? 'Ocultar' : 'Mostrar'"
        (click)="alternar()"
      >
        <app-icono [nombre]="visible() ? 'ojo-tachado' : 'ojo'" />
      </button>
      @if (visible() && conCopiar()) {
        <button
          type="button"
          class="numero-cuenta__boton"
          [attr.aria-label]="copiado() ? 'Número de cuenta copiado' : 'Copiar número de cuenta'"
          [attr.title]="copiado() ? 'Copiado' : 'Copiar'"
          (click)="copiar()"
        >
          <app-icono [nombre]="copiado() ? 'check' : 'copiar'" />
        </button>
      }
    </span>
  `,
})
export class NumeroCuenta {
  /** Número completo (solo vive en memoria; se muestra únicamente si la persona lo pide). */
  readonly numero = input.required<string>();
  readonly enmascarado = input.required<string>();
  /** Texto antes del número, p. ej. "Cuenta". */
  readonly prefijo = input('');
  /** Botón "copiar" con el número visible; en la franja del inicio no cabe junto al saldo. */
  readonly conCopiar = input(true);

  protected readonly visible = signal(false);
  protected readonly copiado = signal(false);
  protected readonly agrupado = computed(() => agruparCuenta(this.numero()));

  private temporizador: ReturnType<typeof setTimeout> | undefined;

  constructor() {
    inject(DestroyRef).onDestroy(() => clearTimeout(this.temporizador));
  }

  protected alternar(): void {
    clearTimeout(this.temporizador);
    this.copiado.set(false);
    const mostrar = !this.visible();
    this.visible.set(mostrar);
    if (mostrar) this.temporizador = setTimeout(() => this.visible.set(false), VISIBLE_MS);
  }

  protected async copiar(): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.numero());
      this.copiado.set(true);
    } catch {
      this.copiado.set(false);
    }
  }
}
