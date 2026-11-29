import { Component, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { ResultadoPago } from '../../domain/models/pago';
import { ComprobantePago } from './comprobante-pago';

const RECHAZADO: ResultadoPago = {
  numCuentaEnmascarada: '********4049',
  upc: '16BKEPJFIA',
  estatus: 'RECHAZADA',
  motivo: 'RECHAZADO_PROVEEDOR',
  monto: 100,
  saldoRestante: null,
  folio: null,
  idTx: null,
  identificadorOperacion: '16BKEPJFIA',
  pinServicio: null,
  leyenda: null,
  servicio: 'Telcel',
  producto: 'Recárgate el cel $100',
  referenciaEnmascarada: null,
  telefonoEnmascarado: '******7363',
  fechaTransaccion: '2026-11-27T19:44:05',
  fechaEnvio: '2026-11-27T19:44:03',
  numeroAutorizacion: '-1',
  mensajeProveedor: 'Origen no válido',
  leyendaProducto: 'Para aclaraciones llama al *264 desde tu Telcel.',
};

@Component({
  imports: [ComprobantePago],
  template: `<app-comprobante-pago [pago]="pago()" />`,
})
class Anfitrion {
  pago = signal<ResultadoPago>(RECHAZADO);
}

describe('ComprobantePago de una operación rechazada', () => {
  function crear(pago: ResultadoPago = RECHAZADO) {
    TestBed.configureTestingModule({ providers: [provideRouter([])] });
    const f = TestBed.createComponent(Anfitrion);
    f.componentInstance.pago.set(pago);
    f.detectChanges();
    return f.nativeElement as HTMLElement;
  }

  it('lleva producto, "Operación rechazada", mensaje, autorización, UPC, fecha enviada y leyenda', () => {
    const el = crear();
    const texto = el.textContent ?? '';
    expect(el.querySelector('h1')?.textContent).toContain('Operación rechazada');
    expect(texto).toContain('Recárgate el cel $100');
    expect(el.querySelector('[data-prueba=mensaje]')?.textContent).toBe('Origen no válido');
    expect(el.querySelector('[data-prueba=autorizacion]')?.textContent).toBe('-1');
    expect(texto).toContain('UPC');
    expect(texto).toContain('16BKEPJFIA');
    expect(texto).toContain('Fecha del pago');
    expect(texto).toMatch(/27 nov 2026, 19:44/);
    expect(el.querySelector('[data-prueba=leyenda]')?.textContent).toContain('*264');
  });

  it('sin mensaje del proveedor usa el texto amigable', () => {
    const el = crear({ ...RECHAZADO, mensajeProveedor: null, motivo: 'ERROR_GESTOPAGO' });
    expect(el.querySelector('[data-prueba=mensaje]')?.textContent?.trim().length).toBeGreaterThan(0);
    expect(el.textContent).not.toContain('IP=');
  });

  it('un pago exitoso no muestra los datos del rechazo', () => {
    const el = crear({ ...RECHAZADO, estatus: 'CONFIRMADA', motivo: null, folio: '0098765' });
    expect(el.querySelector('[data-prueba=mensaje]')).toBeNull();
    expect(el.querySelector('[data-prueba=leyenda]')).toBeNull();
    expect(el.textContent).toContain('Folio');
  });
});
