import { Component } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { NumeroCuenta, VISIBLE_MS, agruparCuenta } from './numero-cuenta';

@Component({
  imports: [NumeroCuenta],
  template: `<app-numero-cuenta numero="720269438052" enmascarado="********8052" prefijo="Cuenta" />`,
})
class Anfitrion {}

describe('NumeroCuenta', () => {
  it('agrupa de 4 en 4', () => {
    expect(agruparCuenta('720269438052')).toBe('7202 6943 8052');
  });

  it('empieza oculto, se muestra con el botón y se oculta solo a los 30 s', () => {
    vi.useFakeTimers();
    const f = TestBed.createComponent(Anfitrion);
    f.detectChanges();
    const el = f.nativeElement as HTMLElement;
    const valor = () => el.querySelector('[data-prueba=numero-cuenta]')!.textContent;
    expect(valor()).toBe('********8052');
    expect(el.textContent).not.toContain('7202');

    (el.querySelector('button') as HTMLButtonElement).click();
    f.detectChanges();
    expect(valor()).toBe('7202 6943 8052');
    expect(el.querySelector('button')!.getAttribute('aria-pressed')).toBe('true');
    expect(el.querySelectorAll('button').length).toBe(2); // también "Copiar"

    vi.advanceTimersByTime(VISIBLE_MS);
    f.detectChanges();
    expect(valor()).toBe('********8052');
    vi.useRealTimers();
  });
});
