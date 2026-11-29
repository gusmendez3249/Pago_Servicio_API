import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { AuthRepository } from '../../../auth/domain/repository/auth-repository';
import { SessionStore } from '../../../../core/session/session-store';
import { Producto } from '../../domain/models/producto';
import { CatalogoRepository } from '../../domain/repository/catalogo-repository';
import { CatalogoPage } from './catalogo-page';
import { PagoRepository } from '../../../pago/domain/repository/pago-repository';
import { SalidaCuentas } from '../../../pago/domain/models/pago';

let cuentas: () => Promise<SalidaCuentas> = async () => ({ tipo: 'cuentas', cuentas: [] });

function producto(i: number, extra: Partial<Producto> = {}): Producto {
  return {
    servicio: `Servicio ${i}`, producto: `Producto ${i}`, idServicio: i, idProducto: i, idCatTipoServicio: null,
    tipoFront: 1, hasDigitoVerificador: false, precio: 10, showAyuda: false, tipoReferencia: null, legend: null,
    logoUrl: null, ayudaUrl: null, categoria: 'Pago de servicios', ...extra,
  };
}

describe('CatalogoPage (conteo de productos)', () => {
  it('muestra todos los productos, incluso con claves idServicio-idProducto repetidas o nulas', async () => {
    const productos = [
      ...Array.from({ length: 10 }, (_, i) => producto(i + 1)),
      producto(1), // misma clave que otro
      producto(1),
      producto(0, { idServicio: null, idProducto: null }),
      producto(0, { idServicio: null, idProducto: null }),
    ];
    TestBed.configureTestingModule({
      providers: [
        provideRouter([]),
        { provide: AuthRepository, useValue: {} },
        { provide: PagoRepository, useValue: { cuentasMias: () => cuentas() } },
        { provide: CatalogoRepository, useValue: { obtenerProductos: async () => ({ ok: true, data: productos, mensaje: '', httpStatus: 200 }) } },
      ],
    });
    TestBed.inject(SessionStore).iniciar({ token: 't', username: 'u', nombreCliente: 'N', rol: 'CLIENTE' });
    const fixture = TestBed.createComponent(CatalogoPage);
    await fixture.whenStable();
    fixture.detectChanges();
    await fixture.whenStable();
    fixture.detectChanges();
    const el = fixture.nativeElement as HTMLElement;
    expect(el.querySelectorAll('ul.lista > li').length).toBe(14);
    expect(el.textContent).toContain('14 servicios encontrados');
    TestBed.inject(SessionStore).cerrar();
  });
});

describe('CatalogoPage (saldo en el inicio)', () => {
  async function pintar(salida: SalidaCuentas) {
    cuentas = async () => salida;
    TestBed.configureTestingModule({
      providers: [
        provideRouter([]),
        { provide: AuthRepository, useValue: {} },
        { provide: PagoRepository, useValue: { cuentasMias: () => cuentas() } },
        { provide: CatalogoRepository, useValue: { obtenerProductos: async () => ({ ok: true, data: [], mensaje: '', httpStatus: 200 }) } },
      ],
    });
    const f = TestBed.createComponent(CatalogoPage);
    await f.whenStable();
    f.detectChanges();
    await f.whenStable();
    f.detectChanges();
    return f.nativeElement as HTMLElement;
  }

  it('muestra el saldo disponible y la cuenta', async () => {
    const el = await pintar({ tipo: 'cuentas', cuentas: [{ numCuenta: '720269438052', numCuentaEnmascarada: '********8052', saldo: 1250.5 }] });
    expect(el.textContent).toContain('Saldo disponible');
    expect(el.querySelector('[data-prueba=saldo]')?.textContent).toContain('1,250.50');
    expect(el.querySelector('[data-prueba=numero-cuenta]')?.textContent).toBe('********8052');
    expect(el.textContent).not.toContain('720269438052');
  });

  it('con varias cuentas suma el saldo', async () => {
    const el = await pintar({
      tipo: 'cuentas',
      cuentas: [
        { numCuenta: '1', numCuentaEnmascarada: '****1', saldo: 100 },
        { numCuenta: '2', numCuentaEnmascarada: '****2', saldo: 50.25 },
      ],
    });
    expect(el.querySelector('[data-prueba=saldo]')?.textContent).toContain('150.25');
    expect(el.textContent).toContain('En 2 cuentas');
  });

  it('si falla lo dice con un texto amigable y deja reintentar', async () => {
    const el = await pintar({ tipo: 'generico' });
    expect(el.textContent).toContain('No pudimos cargar tu saldo.');
    expect(el.textContent).toContain('Reintentar');
  });
});
