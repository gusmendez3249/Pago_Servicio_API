import {
  usuarioBase,
  APELLIDO_MAX,
  APELLIDO_MIN,
  PATRON_CORREO,
  digitoCurpValido,
  edad,
  errorCurp,
  errorRfc,
  nombreSimpleValido,
  nombreValido,
  passwordValida,
} from './reglas-registro';

describe('reglas del registro', () => {
  it('valida el dígito verificador de la CURP', () => {
    expect(digitoCurpValido('PERJ950515HDFRMN06')).toBe(true);
    expect(digitoCurpValido('PERJ950515HDFRMN01')).toBe(false);
  });
  it('la CURP debe coincidir con fecha y sexo', () => {
    expect(errorCurp('PERJ950515HDFRMN06', '1995-05-15', 'MASCULINO')).toBeNull();
    expect(errorCurp('PERJ950515HDFRMN06', '1985-05-15', 'MASCULINO')).toBe('fecha');
    expect(errorCurp('PERJ950515HDFRMN06', '1995-05-15', 'FEMENINO')).toBe('sexo');
    expect(errorCurp('perj', '1995-05-15', 'MASCULINO')).toBe('formato');
  });
  it('el RFC debe corresponder a la CURP y no ser genérico', () => {
    expect(errorRfc('PERJ9505151A2', 'PERJ950515HDFRMN06')).toBeNull();
    expect(errorRfc('XAXX950515AB1', 'PERJ950515HDFRMN06')).toBe('generico');
    expect(errorRfc('LOPJ8505151A2', 'PERJ950515HDFRMN06')).toBe('curp');
  });
  it('calcula la edad cumplida', () => {
    const hoy = new Date(2026, 10, 27);
    expect(edad('2008-11-27', hoy)).toBe(18);
    expect(edad('2008-11-28', hoy)).toBe(17);
    expect(edad('2008-02-30', hoy)).toBeNull();
  });
  it('contraseña y nombres siguen la política del backend', () => {
    expect(passwordValida('Password123!')).toBe(true);
    expect(passwordValida('password123')).toBe(false);
    expect(passwordValida('Pass word1!')).toBe(false);
    expect(nombreValido('Li')).toBe(true);
    expect(nombreValido('L')).toBe(false);
    expect(nombreValido('A'.repeat(62))).toBe(true);
    expect(nombreValido('A'.repeat(63))).toBe(false);
    expect(nombreValido('Ana  María')).toBe(false);
    expect(nombreSimpleValido('María')).toBe(true);
    expect(nombreSimpleValido('Ana María')).toBe(false);
    expect(nombreSimpleValido('L')).toBe(false);
    expect(nombreValido('Li', APELLIDO_MIN, APELLIDO_MAX)).toBe(false);
    expect(nombreValido('A'.repeat(60), APELLIDO_MIN, APELLIDO_MAX)).toBe(true);
    expect(nombreValido('A'.repeat(61), APELLIDO_MIN, APELLIDO_MAX)).toBe(false);
  });

  it('correo con formato estricto', () => {
    for (const valido of ['ana@gmail.com', 'ana.lopez+banco@correo.com.mx', 'a_b@sub-dominio.mx']) {
      expect(PATRON_CORREO.test(valido), valido).toBe(true);
    }
    for (const invalido of ['ana@gmail', 'ana..lopez@gmail.com', '.ana@gmail.com', 'ana.@gmail.com', 'ana@-gmail.com',
      'ana@gmail.c', 'ana@gmail.c0m', 'ana@@gmail.com', 'ana lopez@gmail.com']) {
      expect(PATRON_CORREO.test(invalido), invalido).toBe(false);
    }
  });
});

describe('usuarioBase (igual que el backend)', () => {
  it('nombre.apellido sin acentos, espacios ni ñ', () => {
    expect(usuarioBase('Laura', 'García')).toBe('laura.garcia');
    expect(usuarioBase('Inés', 'De la Cruz')).toBe('ines.delacruz');
    expect(usuarioBase('Ñuria', 'Núñez')).toBe('nuria.nunez');
  });

  it('corta cada parte a 20 letras y queda vacío sin datos', () => {
    expect(usuarioBase('Maximilianoalejandroo', 'Hernandezgutierrezlopez')).toBe('maximilianoalejandro.hernandezgutierrezlo');
    expect(usuarioBase('', 'García')).toBe('');
  });
});
