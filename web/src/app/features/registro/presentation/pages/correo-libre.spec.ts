import { FormControl } from '@angular/forms';
import { firstValueFrom, Observable } from 'rxjs';
import { correoLibre } from './registro-page';

describe('correoLibre (aviso en vivo de correo registrado)', () => {
  async function validar(disponible: boolean | 'falla') {
    const validador = correoLibre(async () =>
      disponible === 'falla'
        ? { ok: false, tipo: 'red', mensaje: 'x', httpStatus: 0 } as never
        : { ok: true, data: { disponible }, mensaje: '', httpStatus: 200 } as never,
    );
    return firstValueFrom(validador(new FormControl('ana@gmail.com')) as Observable<unknown>);
  }

  it('marca ocupado si el correo ya tiene cuenta', async () => {
    expect(await validar(false)).toEqual({ ocupado: true });
  });

  it('no marca nada si está libre o si la consulta falla', async () => {
    expect(await validar(true)).toBeNull();
    expect(await validar('falla')).toBeNull();
  });
});
