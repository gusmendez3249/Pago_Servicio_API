import { Component, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { Autorizacion } from '../../domain/models/pago';
import { ModalConfirmacion } from './modal-confirmacion';

@Component({
  imports: [ModalConfirmacion],
  template: `<app-modal-confirmacion [total]="250" [procesando]="procesando()" [aviso]="aviso()" (confirmar)="enviadas.push($event)" (cancelar)="cancelados = cancelados + 1" />`,
})
class Anfitrion {
  procesando = signal(false);
  aviso = signal<string | null>(null);
  enviadas: Autorizacion[] = [];
  cancelados = 0;
}

describe('ModalConfirmacion', () => {
  function crear() {
    const f = TestBed.createComponent(Anfitrion);
    f.detectChanges();
    const el: HTMLElement = f.nativeElement;
    return {
      f,
      el,
      password: el.querySelector('#pago-password') as HTMLInputElement,
      codigo: el.querySelector('#pago-codigo') as HTMLInputElement,
      boton: () => el.querySelector('button[type=submit]') as HTMLButtonElement,
    };
  }

  function escribir(campo: HTMLInputElement, valor: string) {
    campo.value = valor;
    campo.dispatchEvent(new Event('input'));
  }

  it('es un diálogo modal accesible: contraseña oculta y código numérico de 6 dígitos', () => {
    const { el, password, codigo } = crear();
    expect(el.querySelector('[role=dialog]')?.getAttribute('aria-modal')).toBe('true');
    expect(password.type).toBe('password');
    expect(password.getAttribute('autocomplete')).toBe('current-password');
    expect(codigo.getAttribute('inputmode')).toBe('numeric');
    expect(codigo.getAttribute('maxlength')).toBe('6');
    expect(codigo.getAttribute('autocomplete')).toBe('one-time-code');
    expect(el.textContent).toContain('$250.00');
  });

  it('habilita Confirmar solo con contraseña y 6 dígitos, y borra ambos al enviar', () => {
    const { f, el, password, codigo, boton } = crear();
    escribir(codigo, '12a4');
    f.detectChanges();
    expect(codigo.value).toBe('124');
    expect(el.textContent).toContain('El código tiene 6 dígitos.');
    expect(boton().disabled).toBe(true);

    escribir(codigo, '123456');
    f.detectChanges();
    expect(boton().disabled).toBe(true);

    escribir(password, 'Clave#2026x');
    f.detectChanges();
    expect(boton().disabled).toBe(false);
    boton().click();
    f.detectChanges();
    expect(f.componentInstance.enviadas).toEqual([{ password: 'Clave#2026x', codigo: '123456' }]);
    expect(password.value).toBe('');
    expect(codigo.value).toBe('');
  });

  it('Escape cancela salvo mientras procesa', () => {
    const { f, el } = crear();
    el.querySelector('app-modal-confirmacion')!.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    expect(f.componentInstance.cancelados).toBe(1);
    f.componentInstance.procesando.set(true);
    f.detectChanges();
    el.querySelector('app-modal-confirmacion')!.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    expect(f.componentInstance.cancelados).toBe(1);
  });

  it('muestra el aviso de autorización incorrecta', () => {
    const { f, el } = crear();
    f.componentInstance.aviso.set('La contraseña o el código no son correctos. Te quedan 2 intentos.');
    f.detectChanges();
    expect(el.textContent).toContain('Te quedan 2 intentos.');
  });
});
