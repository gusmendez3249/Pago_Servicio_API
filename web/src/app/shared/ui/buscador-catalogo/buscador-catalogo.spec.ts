import { Component } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { FormControl, ReactiveFormsModule } from '@angular/forms';
import { BuscadorCatalogo, claveBusqueda, filtrarCatalogo } from './buscador-catalogo';

const OPCIONES = ['Médico', 'Mecánico', 'Comerciante', 'Ingeniero mecánico', 'Contador'];

@Component({
  imports: [BuscadorCatalogo, ReactiveFormsModule],
  template: `<app-buscador-catalogo idCampo="ocupacion" etiqueta="Ocupación" [opciones]="opciones" [formControl]="control" />`,
})
class Anfitrion {
  opciones = OPCIONES;
  control = new FormControl('');
}

describe('BuscadorCatalogo', () => {
  it('filtra sin acentos y pone primero lo que empieza con lo escrito', () => {
    expect(claveBusqueda('  MÉDICO  ')).toBe('medico');
    expect(filtrarCatalogo(OPCIONES, 'mec')).toEqual(['Mecánico', 'Ingeniero mecánico']);
    expect(filtrarCatalogo(OPCIONES, 'zzz')).toEqual([]);
    expect(filtrarCatalogo(OPCIONES, '', 2)).toEqual(['Médico', 'Mecánico']);
  });

  it('se elige con flechas y Enter, y la lista se cierra', () => {
    const f = TestBed.createComponent(Anfitrion);
    f.detectChanges();
    const input = f.nativeElement.querySelector('input') as HTMLInputElement;
    input.dispatchEvent(new Event('focus'));
    input.value = 'mec';
    input.dispatchEvent(new Event('input'));
    f.detectChanges();
    expect(input.getAttribute('aria-expanded')).toBe('true');
    expect(f.nativeElement.querySelectorAll('[role=option]').length).toBe(2);
    expect(f.nativeElement.querySelector('[role=option] strong')?.textContent).toBe('Mec');

    input.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown' }));
    input.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter' }));
    f.detectChanges();
    expect(f.componentInstance.control.value).toBe('Ingeniero mecánico');
    expect(f.nativeElement.querySelector('[role=listbox]')).toBeNull();
  });

  it('al salir, un texto que coincide se guarda como está en el catálogo', () => {
    const f = TestBed.createComponent(Anfitrion);
    f.detectChanges();
    const input = f.nativeElement.querySelector('input') as HTMLInputElement;
    input.value = 'medico';
    input.dispatchEvent(new Event('input'));
    input.dispatchEvent(new Event('blur'));
    f.detectChanges();
    expect(f.componentInstance.control.value).toBe('Médico');
    expect(f.componentInstance.control.touched).toBe(true);
  });
});
