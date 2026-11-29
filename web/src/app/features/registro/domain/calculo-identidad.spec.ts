import {
  DatosIdentidad,
  curpCompleta,
  diferenciadorValido,
  digitoVerificadorCurp,
  normalizar,
  prefijoCurp,
  prefijoRfc,
} from './calculo-identidad';

const persona = (p: Partial<DatosIdentidad>): DatosIdentidad => ({
  nombre: 'Laura',
  apellidoPaterno: 'Garcia',
  apellidoMaterno: 'Lopez',
  fechaNacimiento: '1995-03-12',
  sexo: 'FEMENINO',
  entidad: 'GT',
  ...p,
});

describe('cálculo de CURP y RFC', () => {
  it('CURP públicas conocidas: el cálculo y el dígito verificador coinciden', () => {
    // Andrés Manuel López Obrador: LOOA531113HTCPBN07
    const amlo = persona({ nombre: 'Andrés', segundoNombre: 'Manuel', apellidoPaterno: 'López', apellidoMaterno: 'Obrador',
      fechaNacimiento: '1953-11-13', sexo: 'MASCULINO', entidad: 'TC' });
    expect(prefijoCurp(amlo)).toBe('LOOA531113HTCPBN');
    expect(curpCompleta(amlo, '0')).toBe('LOOA531113HTCPBN07');
    expect(prefijoRfc(amlo)).toBe('LOOA531113');

    // Enrique Peña Nieto: PXNE660720HMCXTN06 (PENE es altisonante; la Ñ interna cuenta como X)
    const epn = persona({ nombre: 'Enrique', apellidoPaterno: 'Peña', apellidoMaterno: 'Nieto', fechaNacimiento: '1966-07-20',
      sexo: 'MASCULINO', entidad: 'MC' });
    expect(prefijoCurp(epn)).toBe('PXNE660720HMCXTN');
    expect(curpCompleta(epn, '0')).toBe('PXNE660720HMCXTN06');
    expect(prefijoRfc(epn)).toBe('PENX660720');
  });

  it('María o José con segundo nombre: se usa el segundo', () => {
    const d = persona({ nombre: 'María', segundoNombre: 'Fernanda' });
    expect(prefijoCurp(d)!.slice(0, 4)).toBe('GALF');
    expect(prefijoCurp(d)!.slice(13)).toBe('RPR');
    expect(prefijoCurp(persona({ nombre: 'María' }))!.slice(0, 4)).toBe('GALM');
  });

  it('apellidos compuestos ignoran partículas y la Ñ inicial cambia por X en la CURP', () => {
    expect(prefijoCurp(persona({ apellidoPaterno: 'De la Cruz' }))!.slice(0, 4)).toBe('CULL');
    expect(prefijoCurp(persona({ apellidoPaterno: 'Ñuñez' }))!.slice(0, 4)).toBe('XULL');
  });

  it('RFC con apellido paterno de dos letras usa las dos primeras del nombre', () => {
    expect(prefijoRfc(persona({ apellidoPaterno: 'Ek', nombre: 'Laura' }))).toBe('ELLA950312');
  });

  it('sin datos completos o con sexo Otro no se calcula la CURP', () => {
    expect(prefijoCurp(persona({ fechaNacimiento: '' }))).toBeNull();
    expect(prefijoCurp(persona({ sexo: 'OTRO' }))).toBeNull();
    expect(prefijoCurp(persona({ entidad: '' }))).toBeNull();
    expect(prefijoRfc(persona({ sexo: 'OTRO' }))).toBe('GALL950312');
  });

  it('el diferenciador es dígito antes de 2000 y letra desde 2000', () => {
    expect(diferenciadorValido('0', '1995-03-12')).toBe(true);
    expect(diferenciadorValido('A', '1995-03-12')).toBe(false);
    expect(diferenciadorValido('A', '2004-01-01')).toBe(true);
    expect(diferenciadorValido('0', '2004-01-01')).toBe(false);
    expect(curpCompleta(persona({}), 'A')).toBeNull();
  });

  it('normaliza acentos y diéresis pero conserva la Ñ', () => {
    expect(normalizar('  Ángel  Güemes Ñandú ')).toBe('ANGEL GUEMES ÑANDU');
    expect(digitoVerificadorCurp('corto')).toBeNull();
  });
});
