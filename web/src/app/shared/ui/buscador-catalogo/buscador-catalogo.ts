import { ChangeDetectionStrategy, Component, ElementRef, computed, forwardRef, input, signal, viewChild } from '@angular/core';
import { ControlValueAccessor, NG_VALUE_ACCESSOR } from '@angular/forms';
import { Entrada } from '../../entrada/entrada.directive';
import { Icono } from '../icono/icono';

/** Sin acentos, en minúsculas y con espacios simples: así "medico" encuentra "Médico". */
export function claveBusqueda(texto: string): string {
  return texto
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

/** Opciones que contienen lo escrito; primero las que empiezan con ello. */
export function filtrarCatalogo(opciones: readonly string[], texto: string, maximo = 8): string[] {
  const q = claveBusqueda(texto);
  if (!q) return opciones.slice(0, maximo);
  const empiezan: string[] = [];
  const contienen: string[] = [];
  for (const o of opciones) {
    const k = claveBusqueda(o);
    if (k.startsWith(q)) empiezan.push(o);
    else if (k.includes(q)) contienen.push(o);
  }
  return [...empiezan, ...contienen].slice(0, maximo);
}

interface Trozo {
  texto: string;
  resaltado: boolean;
}

/**
 * Buscador con lista desplegable que solo acepta valores del catálogo (patrón combobox de WAI-ARIA).
 * Filtra letra por letra sin importar acentos ni mayúsculas, se maneja con flechas, Enter y Escape, y al salir
 * del campo un texto que coincide con una opción se reemplaza por la opción tal como está en el catálogo.
 */
@Component({
  selector: 'app-buscador-catalogo',
  imports: [Entrada, Icono],
  changeDetection: ChangeDetectionStrategy.OnPush,
  providers: [{ provide: NG_VALUE_ACCESSOR, useExisting: forwardRef(() => BuscadorCatalogo), multi: true }],
  styleUrl: './buscador-catalogo.scss',
  template: `
    <div class="campo buscador-catalogo" [class.buscador-catalogo--abierto]="abierta()">
      <label class="campo__etiqueta" [for]="idCampo()">{{ etiqueta() }}</label>
      <input
        #campo
        class="campo__input buscador-catalogo__input"
        type="text"
        role="combobox"
        appEntrada="texto"
        placeholder=" "
        autocomplete="off"
        spellcheck="false"
        [id]="idCampo()"
        [attr.maxlength]="maximo()"
        [value]="texto()"
        [disabled]="deshabilitado()"
        aria-autocomplete="list"
        [attr.aria-expanded]="abierta()"
        [attr.aria-controls]="idLista()"
        [attr.aria-activedescendant]="activa() >= 0 ? idLista() + '-' + activa() : null"
        [attr.aria-invalid]="invalido() ? 'true' : null"
        [attr.aria-describedby]="descripcion()"
        (input)="alEscribir($any($event.target).value)"
        (focus)="abrir()"
        (blur)="alSalir()"
        (keydown)="alTeclear($event)"
      />
      <app-icono class="buscador-catalogo__lupa" nombre="buscar" aria-hidden="true" />
      @if (abierta()) {
        <ul class="buscador-catalogo__lista" role="listbox" [id]="idLista()" [attr.aria-label]="etiqueta()">
          @for (o of resultados(); track o; let i = $index) {
            <li
              role="option"
              class="buscador-catalogo__opcion"
              [id]="idLista() + '-' + i"
              [class.buscador-catalogo__opcion--activa]="i === activa()"
              [attr.aria-selected]="i === activa()"
              (mousedown)="$event.preventDefault()"
              (click)="elegir(o)"
              (mouseenter)="activa.set(i)"
            >
              @for (t of trozos(o); track $index) {
                @if (t.resaltado) {<strong>{{ t.texto }}</strong>} @else {<span>{{ t.texto }}</span>}
              }
            </li>
          } @empty {
            <li class="buscador-catalogo__vacio" role="presentation">Sin coincidencias. Prueba con otra palabra.</li>
          }
        </ul>
      }
    </div>
  `,
})
export class BuscadorCatalogo implements ControlValueAccessor {
  readonly opciones = input<readonly string[]>([]);
  readonly etiqueta = input.required<string>();
  readonly idCampo = input.required<string>();
  readonly maximo = input(60);
  /** Id del texto de ayuda o error (aria-describedby). */
  readonly descripcion = input<string | null>(null);
  readonly invalido = input(false);

  protected readonly texto = signal('');
  protected readonly abierta = signal(false);
  protected readonly activa = signal(-1);
  protected readonly deshabilitado = signal(false);
  protected readonly idLista = computed(() => `${this.idCampo()}-lista`);
  protected readonly resultados = computed(() => filtrarCatalogo(this.opciones(), this.texto()));

  private readonly campo = viewChild<ElementRef<HTMLInputElement>>('campo');
  private alCambiar: (valor: string) => void = () => undefined;
  private alTocar: () => void = () => undefined;

  writeValue(valor: string | null): void {
    this.texto.set(valor ?? '');
  }

  registerOnChange(fn: (valor: string) => void): void {
    this.alCambiar = fn;
  }

  registerOnTouched(fn: () => void): void {
    this.alTocar = fn;
  }

  setDisabledState(deshabilitado: boolean): void {
    this.deshabilitado.set(deshabilitado);
  }

  /** Divide la opción para resaltar en negritas la parte que coincide con lo escrito. */
  protected trozos(opcion: string): Trozo[] {
    const q = claveBusqueda(this.texto());
    const i = q ? claveBusqueda(opcion).indexOf(q) : -1;
    if (i < 0) return [{ texto: opcion, resaltado: false }];
    return [
      { texto: opcion.slice(0, i), resaltado: false },
      { texto: opcion.slice(i, i + q.length), resaltado: true },
      { texto: opcion.slice(i + q.length), resaltado: false },
    ].filter((t) => t.texto);
  }

  protected abrir(): void {
    this.abierta.set(true);
    this.activa.set(-1);
  }

  protected alEscribir(valor: string): void {
    this.texto.set(valor);
    this.abierta.set(true);
    this.activa.set(this.resultados().length ? 0 : -1);
    this.alCambiar(valor);
  }

  protected elegir(opcion: string): void {
    this.texto.set(opcion);
    this.alCambiar(opcion);
    this.abierta.set(false);
    this.activa.set(-1);
  }

  protected alSalir(): void {
    // Un texto que coincide con una opción se guarda tal como está en el catálogo
    const exacta = this.opciones().find((o) => claveBusqueda(o) === claveBusqueda(this.texto()));
    if (exacta && exacta !== this.texto()) this.elegir(exacta);
    this.abierta.set(false);
    this.alTocar();
  }

  protected alTeclear(e: KeyboardEvent): void {
    const total = this.resultados().length;
    switch (e.key) {
      case 'ArrowDown':
        e.preventDefault();
        this.abierta.set(true);
        if (total) this.activa.set((this.activa() + 1) % total);
        break;
      case 'ArrowUp':
        e.preventDefault();
        if (total) this.activa.set(this.activa() <= 0 ? total - 1 : this.activa() - 1);
        break;
      case 'Enter':
        if (this.abierta() && this.activa() >= 0) {
          e.preventDefault();
          this.elegir(this.resultados()[this.activa()]);
        }
        break;
      case 'Escape':
        if (this.abierta()) {
          e.preventDefault();
          this.abierta.set(false);
        }
        break;
    }
  }

  focus(): void {
    this.campo()?.nativeElement.focus();
  }
}
