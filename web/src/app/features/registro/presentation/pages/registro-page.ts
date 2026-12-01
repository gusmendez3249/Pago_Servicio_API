import { Entrada } from '../../../../shared/entrada/entrada.directive';
import { ChangeDetectionStrategy, Component, ElementRef, inject, signal, viewChild } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { AbstractControl, AsyncValidatorFn, FormControl, FormGroup, ReactiveFormsModule, ValidationErrors, Validators } from '@angular/forms';
import { catchError, from, map, of, switchMap, timer } from 'rxjs';
import { Result } from '../../../../core/http/result';
import { RouterLink } from '@angular/router';
import { mensajeGenerico } from '../../../../core/error/mensajes-error';
import { Banner } from '../../../../shared/ui/banner/banner';
import { Icono } from '../../../../shared/ui/icono/icono';
import { Logotipo } from '../../../../shared/ui/logotipo/logotipo';
import { Pasos } from '../../../../shared/ui/pasos/pasos';
import { formatoMoneda } from '../../../catalogo/domain/models/producto-reglas';
import { CodigoPostal, CuentaCreada, Nacionalidad, RangoIngreso, RegistroApi, SolicitudRegistro } from '../../data/registro-api';
import { BuscadorCatalogo, claveBusqueda } from '../../../../shared/ui/buscador-catalogo/buscador-catalogo';
import {
  DatosIdentidad,
  ENTIDADES_NACIMIENTO,
  curpCompleta,
  diferenciadorValido,
  digitoVerificadorCurp,
  homoclaveRfcValida,
  prefijoCurp,
  prefijoRfc,
} from '../../domain/calculo-identidad';
import {
  APELLIDO_MAX,
  APELLIDO_MIN,
  CALLE_MAX,
  NOMBRE_MAX,
  NOMBRE_MIN,
  PATRON_CORREO,
  PATRON_TEXTO_SEGURO,
  usuarioBase,
  edad,
  errorCurp,
  errorRfc,
  nombreSimpleValido,
  nombreValido,
  passwordValida,
} from '../../domain/reglas-registro';

const PASOS = ['Tus datos', 'Contacto y domicilio', 'Trabajo', 'Acceso'] as const;

/** Campos de cada paso: al continuar solo se valida el paso actual. */
/** 'yyyy-mm-dd' de hoy menos n años (hora local). */
function fechaHaceAnios(anios: number, hoy = new Date()): string {
  const f = new Date(hoy.getFullYear() - anios, hoy.getMonth(), hoy.getDate());
  const dos = (n: number) => String(n).padStart(2, '0');
  return `${f.getFullYear()}-${dos(f.getMonth() + 1)}-${dos(f.getDate())}`;
}

const CAMPOS_POR_PASO: readonly (readonly string[])[] = [
  ['nombre', 'segundoNombre', 'tercerNombre', 'apellidoPaterno', 'apellidoMaterno', 'fechaNacimiento', 'sexo', 'estadoCivil', 'nacionalidad', 'estadoNacimiento', 'curp', 'rfc'],
  ['correo', 'telefono', 'codigoPostal', 'estado', 'municipio', 'colonia', 'calle', 'numeroExterior', 'numeroInterior'],
  ['ocupacion', 'empresa', 'rangoIngreso'],
  ['password', 'confirmacion'],
];

/** Campo del backend (datosPersonales.curp…) → control del formulario. */
const CONTROL_DE_CAMPO: Record<string, string> = {
  'datosPersonales.nombre': 'nombre',
  'datosPersonales.segundoNombre': 'segundoNombre',
  'datosPersonales.tercerNombre': 'tercerNombre',
  'datosPersonales.apellidoPaterno': 'apellidoPaterno',
  'datosPersonales.apellidoMaterno': 'apellidoMaterno',
  'datosPersonales.fechaNacimiento': 'fechaNacimiento',
  'datosPersonales.sexo': 'sexo',
  'datosPersonales.estadoCivil': 'estadoCivil',
  'datosPersonales.nacionalidad': 'nacionalidad',
  'datosPersonales.curp': 'curp',
  'datosPersonales.rfc': 'rfc',
  'datosContacto.correo': 'correo',
  'datosContacto.telefonoMovil': 'telefono',
  'domicilio.calle': 'calle',
  'domicilio.numeroExterior': 'numeroExterior',
  'domicilio.numeroInterior': 'numeroInterior',
  'domicilio.colonia': 'colonia',
  'domicilio.municipio': 'municipio',
  'domicilio.estado': 'estado',
  'domicilio.codigoPostal': 'codigoPostal',
  'informacionLaboral.ocupacion': 'ocupacion',
  'informacionLaboral.ocupacionDelCatalogo': 'ocupacion',
  'informacionLaboral.empresa': 'empresa',
  'informacionLaboral.rangoIngreso': 'rangoIngreso',
  'informacionLaboral.rangoIngresoDelCatalogo': 'rangoIngreso',
  'loginCredenciales.password': 'password',
};

const texto = (max: number, requerido = true) => [
  ...(requerido ? [Validators.required] : []),
  Validators.maxLength(max),
  Validators.pattern(PATRON_TEXTO_SEGURO),
];

const nombre =
  (requerido = true, minimo = NOMBRE_MIN, maximo = NOMBRE_MAX) =>
  (c: AbstractControl): ValidationErrors | null => {
    const v = String(c.value ?? '').trim();
    if (!v) return requerido ? { required: true } : null;
    return nombreValido(v, minimo, maximo) ? null : { nombre: true };
  };
const apellido = () => nombre(true, APELLIDO_MIN, APELLIDO_MAX);
/** Primer, segundo y tercer nombre: uno por campo, sin espacios. */
const nombreSimple =
  (requerido = true) =>
  (c: AbstractControl): ValidationErrors | null => {
    const v = String(c.value ?? '').trim();
    if (!v) return requerido ? { required: true } : null;
    if (/\s/.test(v)) return { espacio: true };
    return nombreSimpleValido(v) ? null : { nombre: true };
  };

/** Estado de la consulta del código postal. */
export type EstadoCodigoPostal = 'vacio' | 'buscando' | 'encontrado' | 'noExiste' | 'sinServicio';

/**
 * Aviso en vivo de correo ya registrado: consulta medio segundo después de dejar de escribir (Angular cancela la
 * consulta anterior si el correo cambia). Si la consulta falla no se bloquea: el servidor lo vuelve a revisar al final.
 */
export function correoLibre(consultar: (correo: string) => Promise<Result<{ disponible: boolean }>>): AsyncValidatorFn {
  return (control: AbstractControl) =>
    timer(500).pipe(
      switchMap(() => from(consultar(String(control.value).trim()))),
      map((r): ValidationErrors | null => (r.ok && r.data?.disponible === false ? { ocupado: true } : null)),
      catchError(() => of(null)),
    );
}

@Component({
  selector: 'app-registro-page',
  imports: [Banner, BuscadorCatalogo, Icono, Logotipo, Pasos, ReactiveFormsModule, RouterLink, Entrada],
  templateUrl: './registro-page.html',
  styleUrls: ['../../../auth/presentation/pages/login-page.scss', './registro-page.scss'],
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class RegistroPage {
  private readonly api = inject(RegistroApi);
  private readonly titulo = viewChild<ElementRef<HTMLElement>>('titulo');

  protected readonly pasos = PASOS;
  protected readonly paso = signal(0);
  protected readonly enviando = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly creada = signal<CuentaCreada | null>(null);
  protected readonly nacionalidades = signal<Nacionalidad[]>([]);
  protected readonly verPassword = signal(false);
  /** El selector de fecha solo ofrece fechas de personas de 18 a 100 años. */
  protected readonly fechaMaxima = fechaHaceAnios(18);
  protected readonly fechaMinima = fechaHaceAnios(100);
  /** Errores que devolvió el servidor por control (texto amigable fijo). */
  protected readonly rechazados = signal<Record<string, string>>({});

  protected readonly form = new FormGroup({
    nombre: new FormControl('', { nonNullable: true, validators: nombreSimple() }),
    segundoNombre: new FormControl('', { nonNullable: true, validators: nombreSimple(false) }),
    tercerNombre: new FormControl('', { nonNullable: true, validators: nombreSimple(false) }),
    apellidoPaterno: new FormControl('', { nonNullable: true, validators: apellido() }),
    apellidoMaterno: new FormControl('', { nonNullable: true, validators: apellido() }),
    fechaNacimiento: new FormControl('', { nonNullable: true, validators: Validators.required }),
    sexo: new FormControl('', { nonNullable: true, validators: Validators.required }),
    estadoCivil: new FormControl('', { nonNullable: true, validators: Validators.required }),
    nacionalidad: new FormControl('MEXICANA', { nonNullable: true, validators: Validators.required }),
    curp: new FormControl('', { nonNullable: true, validators: Validators.required }),
    rfc: new FormControl('', { nonNullable: true, validators: Validators.required }),
    /** Estado de nacimiento: forma parte de la CURP (posiciones 12 y 13). */
    estadoNacimiento: new FormControl('', { nonNullable: true, validators: Validators.required }),
    /** Lo único que el usuario agrega: el diferenciador de la CURP (1) y la homoclave del RFC (3). */
    homoclaveCurp: new FormControl('', { nonNullable: true }),
    homoclaveRfc: new FormControl('', { nonNullable: true }),
    correo: new FormControl('', {
      nonNullable: true,
      validators: [Validators.required, Validators.maxLength(100), Validators.pattern(PATRON_CORREO)],
      // Aviso en vivo si el correo ya tiene cuenta (medio segundo después de dejar de escribir)
      asyncValidators: correoLibre((correo) => this.api.correoDisponible(correo)),
    }),
    /** Se muestra agrupado (418 123 4567); se envían solo los 10 dígitos. */
    telefono: new FormControl('', { nonNullable: true, validators: [Validators.required, Validators.pattern(/^[1-9][0-9]{2} [0-9]{3} [0-9]{4}$/)] }),
    calle: new FormControl('', { nonNullable: true, validators: texto(CALLE_MAX) }),
    numeroExterior: new FormControl('', { nonNullable: true, validators: [Validators.required, Validators.pattern(/^[0-9]{1,10}$/)] }),
    numeroInterior: new FormControl('', { nonNullable: true, validators: texto(20, false) }),
    colonia: new FormControl('', { nonNullable: true, validators: texto(100) }),
    municipio: new FormControl('', { nonNullable: true, validators: texto(100) }),
    estado: new FormControl('', { nonNullable: true, validators: texto(100) }),
    codigoPostal: new FormControl('', { nonNullable: true, validators: [Validators.required, Validators.pattern(/^\d{5}$/)] }),
    ocupacion: new FormControl('', { nonNullable: true, validators: [Validators.required, Validators.maxLength(60)] }),
    empresa: new FormControl('', { nonNullable: true, validators: texto(100) }),
    rangoIngreso: new FormControl('', { nonNullable: true, validators: Validators.required }),
    password: new FormControl('', { nonNullable: true, validators: Validators.required }),
    confirmacion: new FormControl('', { nonNullable: true, validators: Validators.required }),
  });

  protected readonly entidades = ENTIDADES_NACIMIENTO;

  /** Mexicana: los 32 estados y «Nací en el extranjero». Otra nacionalidad: solo «Nací en el extranjero». */
  protected entidadesDisponibles(): readonly { clave: string; nombre: string }[] {
    return this.form.controls.nacionalidad.value === 'MEXICANA'
      ? this.entidades
      : this.entidades.filter((e) => e.clave === 'NE');
  }

  /** Con nacionalidad extranjera el estado de nacimiento queda fijo en NE; al volver a mexicana se elige de nuevo. */
  private acoplarEstadoANacionalidad(nacionalidad: string): void {
    const estado = this.form.controls.estadoNacimiento;
    if (nacionalidad !== 'MEXICANA') {
      estado.setValue('NE');
      estado.disable({ emitEvent: false });
    } else if (estado.disabled) {
      estado.enable({ emitEvent: false });
      estado.setValue('');
    }
  }
  /** Catálogos del perfil laboral (vienen del backend, la única fuente). */
  protected readonly ocupaciones = signal<string[]>([]);
  protected readonly rangosIngreso = signal<RangoIngreso[]>([]);
  protected readonly catalogosNoDisponibles = signal(false);
  /** Escribir la CURP o el RFC completos (casos especiales: RENAPO asignó otra, sexo «Otro»…). */

  /** Código postal: llena estado y municipio y habilita el catálogo de colonias. */
  protected readonly estadoCp = signal<EstadoCodigoPostal>('vacio');
  protected readonly colonias = signal<string[]>([]);
  private consultaCp = 0;

  constructor() {
    void this.cargarNacionalidades();
    void this.cargarCatalogos();
    this.form.controls.codigoPostal.valueChanges.pipe(takeUntilDestroyed()).subscribe((cp) => void this.alCambiarCp(cp));
    this.form.controls.nacionalidad.valueChanges.pipe(takeUntilDestroyed()).subscribe((n) => this.acoplarEstadoANacionalidad(n));
    // CURP y RFC se arman solos con los datos personales y la homoclave
    this.form.valueChanges.pipe(takeUntilDestroyed()).subscribe(() => this.sincronizarIdentidad());
  }

  private datosIdentidad(): DatosIdentidad {
    const v = this.form.getRawValue();
    return {
      nombre: v.nombre,
      segundoNombre: v.segundoNombre,
      apellidoPaterno: v.apellidoPaterno,
      apellidoMaterno: v.apellidoMaterno,
      fechaNacimiento: v.fechaNacimiento,
      sexo: v.sexo,
      entidad: v.estadoNacimiento,
    };
  }

  protected prefijoCurp(): string | null {
    return prefijoCurp(this.datosIdentidad());
  }

  /** Usuario que se asigna (nombre.apellido). Solo se muestra; el backend lo hace único. */
  protected usuarioPropuesto(): string {
    const v = this.form.getRawValue();
    return usuarioBase(v.nombre, v.apellidoPaterno);
  }

  protected prefijoRfc(): string | null {
    return prefijoRfc(this.datosIdentidad());
  }

  /** Partes calculadas de la CURP, con lo que significa cada una. */
  protected segmentosCurp(): { valor: string; pie: string }[] {
    const p = this.prefijoCurp();
    const parte = (i: number, f: number) => (p ? p.slice(i, f) : '·'.repeat(f - i));
    return [
      { valor: parte(0, 4), pie: 'Iniciales' },
      { valor: parte(4, 10), pie: 'Fecha' },
      { valor: parte(10, 11), pie: 'Sexo' },
      { valor: parte(11, 13), pie: 'Estado' },
      { valor: parte(13, 16), pie: 'Letras' },
    ];
  }

  protected segmentosRfc(): { valor: string; pie: string }[] {
    const p = this.prefijoRfc();
    return [
      { valor: p ? p.slice(0, 4) : '····', pie: 'Iniciales' },
      { valor: p ? p.slice(4, 10) : '······', pie: 'Fecha' },
    ];
  }

  /** Dígito verificador que se muestra al final de la CURP (se calcula). */
  protected digitoCurp(): string | null {
    const prefijo = this.prefijoCurp();
    const dif = this.form.controls.homoclaveCurp.value.toUpperCase();
    return prefijo && dif.length === 1 ? digitoVerificadorCurp(prefijo + dif) : null;
  }

  private sincronizarIdentidad(): void {
    const { curp, rfc, homoclaveCurp, homoclaveRfc } = this.form.controls;
    const datos = this.datosIdentidad();
    // La CURP y el RFC siempre son los calculados: no se escriben a mano y cambian al corregir cualquier dato
    const completa = curpCompleta(datos, homoclaveCurp.value) ?? '';
    if (curp.value !== completa) curp.setValue(completa, { emitEvent: false });
    const prefijo = prefijoRfc(datos);
    const h = homoclaveRfc.value.toUpperCase();
    const completo = prefijo && homoclaveRfcValida(h) ? prefijo + h : '';
    if (rfc.value !== completo) rfc.setValue(completo, { emitEvent: false });
  }

  /** Mensaje de los datos que faltan para calcular. */
  private faltaParaCalcular(curp: boolean): string {
    return curp
      ? 'Completa tu nombre, apellidos, fecha de nacimiento, sexo y estado de nacimiento para calcular tu CURP.'
      : 'Completa tu nombre, apellidos y fecha de nacimiento para calcular tu RFC.';
  }

  /** Con 5 dígitos consulta el catálogo; con menos, limpia lo que dependía del código anterior. */
  private async alCambiarCp(cp: string): Promise<void> {
    const consulta = ++this.consultaCp;
    const { estado, municipio, colonia } = this.form.controls;
    if (!/^[0-9]{5}$/.test(cp)) {
      this.estadoCp.set('vacio');
      this.colonias.set([]);
      estado.setValue('');
      municipio.setValue('');
      colonia.setValue('');
      return;
    }
    this.estadoCp.set('buscando');
    const r = await this.api.codigoPostal(cp);
    if (consulta !== this.consultaCp) return; // llegó la respuesta de un código anterior
    if (r.ok) {
      this.aplicarCp(r.data);
      return;
    }
    this.colonias.set([]);
    colonia.setValue('');
    if (r.httpStatus === 404) {
      estado.setValue('');
      municipio.setValue('');
      this.estadoCp.set('noExiste');
    } else {
      // Sin catálogo (red o servicio): se permite escribir estado, municipio y colonia a mano
      this.estadoCp.set('sinServicio');
    }
  }

  private aplicarCp(datos: CodigoPostal): void {
    const { estado, municipio, colonia } = this.form.controls;
    estado.setValue(datos.estado);
    municipio.setValue(datos.municipio);
    this.colonias.set(datos.colonias);
    // Con una sola colonia se elige sola; si la elegida ya no existe en el nuevo código, se borra
    if (datos.colonias.length === 1) colonia.setValue(datos.colonias[0]);
    else if (!datos.colonias.includes(colonia.value)) colonia.setValue('');
    this.estadoCp.set('encontrado');
    this.limpiar('estado');
    this.limpiar('municipio');
  }

  /** Estado y municipio vienen del catálogo; solo se escriben a mano si el catálogo no responde. */
  protected lugarDeSoloLectura(): boolean {
    return this.estadoCp() !== 'sinServicio';
  }

  private cargandoCatalogos = false;

  /** Pide lo que falte de los catálogos; si falla lo reintenta solo (2 veces, a los 3 y 8 segundos). */
  private async cargarCatalogos(esperas: readonly number[] = [3_000, 8_000]): Promise<void> {
    if (this.cargandoCatalogos) return;
    this.cargandoCatalogos = true;
    try {
      for (let intento = 0; ; intento++) {
        const [ocupaciones, rangos] = await Promise.all([
          this.ocupaciones().length ? null : this.api.ocupaciones(),
          this.rangosIngreso().length ? null : this.api.rangosIngreso(),
        ]);
        if (ocupaciones?.ok) this.ocupaciones.set(ocupaciones.data);
        if (rangos?.ok) this.rangosIngreso.set(rangos.data);
        const faltan = !this.ocupaciones().length || !this.rangosIngreso().length;
        if (!faltan || intento >= esperas.length) {
          this.catalogosNoDisponibles.set(faltan);
          return;
        }
        await new Promise((r) => setTimeout(r, esperas[intento]));
      }
    } finally {
      this.cargandoCatalogos = false;
    }
  }

  protected reintentarCatalogos(): void {
    void this.cargarCatalogos();
  }

  /** ¿Lo escrito es una ocupación del catálogo? */
  private ocupacionDelCatalogo(valor: string): boolean {
    const k = claveBusqueda(valor);
    return this.ocupaciones().some((o) => claveBusqueda(o) === k);
  }

  private async cargarNacionalidades(): Promise<void> {
    const r = await this.api.nacionalidades();
    if (r.ok) this.nacionalidades.set(r.data);
  }

  protected control(nombreControl: string): AbstractControl {
    return this.form.get(nombreControl)!;
  }

  /**
   * Mensaje del campo, en vivo: primero el rechazo del servidor; luego las reglas locales en cuanto se escribe
   * (o al salir del campo, o al pulsar Continuar).
   */
  protected mensaje(c: string): string | null {
    const rechazado = this.rechazados()[c];
    if (rechazado) return rechazado;
    const control = this.control(c);
    if (!control.touched && !control.dirty) return null;
    const v = String(control.value ?? '').trim();
    const e = control.errors ?? {};
    const valores = this.form.getRawValue();
    switch (c) {
      case 'nombre':
      case 'segundoNombre':
      case 'tercerNombre':
        if (e['required']) return 'Escribe tu nombre.';
        if (e['espacio']) return 'Escribe un solo nombre, sin espacios. El siguiente va en su propio campo.';
        return e['nombre'] ? `Usa de ${NOMBRE_MIN} a ${NOMBRE_MAX} letras.` : null;
      case 'apellidoPaterno':
      case 'apellidoMaterno':
        if (e['required']) return 'Este dato es obligatorio.';
        return e['nombre'] ? `Usa de ${APELLIDO_MIN} a ${APELLIDO_MAX} letras, con un solo espacio entre palabras.` : null;
      case 'fechaNacimiento': {
        if (e['required']) return 'Indica tu fecha de nacimiento.';
        const anios = edad(v);
        if (anios === null) return 'Revisa la fecha.';
        if (anios < 18) return 'Debes ser mayor de edad para abrir una cuenta.';
        return anios > 120 ? 'Revisa el año de nacimiento.' : null;
      }
      case 'sexo':
      case 'estadoCivil':
      case 'nacionalidad':
        return e['required'] ? 'Elige una opción.' : null;
      case 'estadoNacimiento':
        return e['required'] ? 'Elige tu estado de nacimiento.' : null;
      case 'homoclaveCurp': {
        if (!this.prefijoCurp()) return this.faltaParaCalcular(true);
        const dif = String(control.value ?? '').toUpperCase();
        if (!dif) return 'Escribe el carácter que falta de tu CURP (el penúltimo).';
        if (diferenciadorValido(dif, valores.fechaNacimiento)) return null;
        return Number(valores.fechaNacimiento.slice(0, 4)) < 2000
          ? 'Si naciste antes del 2000, es un número del 0 al 9.'
          : 'Si naciste desde el 2000, es una letra de la A a la Z.';
      }
      case 'homoclaveRfc': {
        if (!this.prefijoRfc()) return this.faltaParaCalcular(false);
        const h = String(control.value ?? '').toUpperCase();
        if (!h) return 'Escribe los 3 caracteres de tu homoclave.';
        return homoclaveRfcValida(h) ? null : 'La homoclave tiene 3 letras o números.';
      }
      case 'curp': {
        if (e['required']) return 'Escribe tu CURP.';
        switch (errorCurp(v.toUpperCase(), valores.fechaNacimiento, valores.sexo)) {
          case 'formato':
            return 'La CURP tiene 18 caracteres. Revísala en tu acta o credencial.';
          case 'digito':
            return 'La CURP no es válida. Revisa el último carácter.';
          case 'fecha':
            return 'La CURP no coincide con tu fecha de nacimiento.';
          case 'sexo':
            return 'La CURP no coincide con el sexo que elegiste.';
          default:
            return null;
        }
      }
      case 'rfc': {
        if (e['required']) return 'Escribe tu RFC.';
        switch (errorRfc(v.toUpperCase(), valores.curp.trim().toUpperCase())) {
          case 'formato':
            return 'El RFC tiene 13 caracteres, con homoclave.';
          case 'generico':
            return 'Usa tu RFC personal, no el genérico.';
          case 'curp':
            return 'El RFC no corresponde a tu CURP.';
          default:
            return null;
        }
      }
      case 'correo':
        if (e['required']) return 'Escribe tu correo.';
        if (e['pattern'] || e['maxlength']) return 'Revisa tu correo (ejemplo: nombre@dominio.com).';
        return e['ocupado'] ? 'Este correo ya tiene una cuenta. Inicia sesión o usa otro correo.' : null;
      case 'telefono':
        return e['required'] ? 'Escribe tu celular.' : e['pattern'] ? 'El celular tiene 10 dígitos, sin el 0 ni el 1 al inicio.' : null;
      case 'ocupacion':
        // Mientras busca no se marca error: se revisa al salir del campo
        if (!control.touched) return null;
        if (e['required']) return 'Busca y elige tu ocupación.';
        if (this.ocupaciones().length && !this.ocupacionDelCatalogo(v)) return 'Elige una ocupación de la lista. Si no está, usa «Otra ocupación».';
        return null;
      case 'rangoIngreso':
        return e['required'] ? 'Elige el rango de tu ingreso mensual.' : null;
      case 'codigoPostal':
        if (e['required']) return 'Escribe tu código postal.';
        if (e['pattern']) return 'El código postal tiene 5 dígitos.';
        return this.estadoCp() === 'noExiste' ? 'No encontramos ese código postal. Revísalo.' : null;
      case 'colonia':
        if (this.estadoCp() === 'vacio' || this.estadoCp() === 'noExiste') return null;
        return e['required'] ? 'Elige tu colonia.' : Object.keys(e).length ? 'Revisa este dato.' : null;
      case 'estado':
      case 'municipio':
        // Con el catálogo los llena el código postal: el aviso va en el código postal
        if (this.lugarDeSoloLectura()) return null;
        return e['required'] ? 'Este dato es obligatorio.' : Object.keys(e).length ? 'Revisa este dato.' : null;
      case 'numeroExterior':
        if (e['required']) return 'Escribe tu número exterior.';
        return e['pattern'] ? 'Solo números, hasta 10 dígitos.' : null;
      case 'calle':
        if (e['required']) return 'Escribe tu calle.';
        return e['maxlength'] ? `La calle admite hasta ${CALLE_MAX} caracteres.` : Object.keys(e).length ? 'Revisa este dato.' : null;
      case 'password':
        if (e['required']) return 'Crea una contraseña.';
        return passwordValida(control.value) ? null : 'Usa de 8 a 72 caracteres, con mayúscula, minúscula, número y un símbolo, sin espacios.';
      case 'confirmacion':
        if (e['required']) return 'Escribe otra vez tu contraseña.';
        return control.value !== valores.password ? 'Las contraseñas no coinciden.' : null;
      default:
        return e['required'] ? 'Este dato es obligatorio.' : Object.keys(e).length ? 'Revisa este dato.' : null;
    }
  }

  protected limpiar(c: string): void {
    this.error.set(null);
    if (!(c in this.rechazados())) return;
    const { [c]: _omitido, ...resto } = this.rechazados();
    this.rechazados.set(resto);
  }

  /** En modo calculado, lo que se valida es la homoclave en lugar de la clave completa. */
  private camposDelPaso(indice: number): readonly string[] {
    return CAMPOS_POR_PASO[indice].map((c) =>
      c === 'curp' ? 'homoclaveCurp' : c === 'rfc' ? 'homoclaveRfc' : c,
    );
  }

  private pasoValido(indice: number): boolean {
    const campos = this.camposDelPaso(indice);
    // Mientras se revisa el correo no se avanza
    if (campos.some((c) => this.control(c).pending)) return false;
    campos.forEach((c) => this.control(c).markAsTouched());
    // En el domicilio, el código postal debe existir en el catálogo (o el catálogo no estar disponible)
    if (indice === 1 && (this.estadoCp() === 'buscando' || this.estadoCp() === 'noExiste')) return false;
    return campos.every((c) => this.mensaje(c) === null);
  }

  protected continuar(): void {
    if (!this.pasoValido(this.paso())) return;
    this.irA(this.paso() + 1);
  }

  protected atras(): void {
    this.irA(this.paso() - 1);
  }

  private irA(indice: number): void {
    this.paso.set(indice);
    // Al llegar al paso del trabajo sin catálogos (p. ej. el servidor estaba dormido), se vuelven a pedir
    if (indice === 2 && this.catalogosNoDisponibles()) void this.cargarCatalogos();
    this.error.set(null);
    queueMicrotask(() => this.titulo()?.nativeElement.focus());
  }

  protected async crear(): Promise<void> {
    if (this.enviando()) return;
    for (let i = 0; i < PASOS.length; i++) {
      if (!this.pasoValido(i)) {
        this.irA(i);
        return;
      }
    }
    this.enviando.set(true);
    this.error.set(null);
    const r = await this.api.registrar(this.solicitud());
    this.enviando.set(false);
    if (r.ok) {
      this.creada.set(r.data);
      this.form.controls.password.reset('');
      this.form.controls.confirmacion.reset('');
      queueMicrotask(() => this.titulo()?.nativeElement.focus());
      return;
    }
    if (r.tipo === 'validacion' && r.campos?.length) {
      const rechazos: Record<string, string> = {};
      for (const campo of r.campos) {
        const c = CONTROL_DE_CAMPO[campo.campo];
        if (c) rechazos[c] = 'Revisa este dato.';
      }
      if (rechazos['curp']) rechazos['homoclaveCurp'] = rechazos['curp'];
      if (rechazos['rfc']) rechazos['homoclaveRfc'] = rechazos['rfc'];
      this.rechazados.set(rechazos);
      const primero = CAMPOS_POR_PASO.findIndex((campos) => campos.some((c) => c in rechazos));
      this.error.set('Revisa los datos marcados.');
      if (primero >= 0) this.irA(primero);
      this.error.set('Revisa los datos marcados.');
      return;
    }
    this.error.set(
      r.httpStatus === 409
        ? 'Alguno de tus datos (CURP, RFC, correo o usuario) ya está registrado. Si ya tienes cuenta, inicia sesión.'
        : mensajeGenerico(r),
    );
  }

  private solicitud(): SolicitudRegistro {
    const v = this.form.getRawValue();
    const t = (s: string) => s.trim();
    return {
      bandera: 1,
      datosPersonales: {
        nombre: t(v.nombre),
        ...(t(v.segundoNombre) ? { segundoNombre: t(v.segundoNombre) } : {}),
        ...(t(v.tercerNombre) ? { tercerNombre: t(v.tercerNombre) } : {}),
        apellidoPaterno: t(v.apellidoPaterno),
        apellidoMaterno: t(v.apellidoMaterno),
        fechaNacimiento: v.fechaNacimiento,
        curp: t(v.curp).toUpperCase(),
        rfc: t(v.rfc).toUpperCase(),
        sexo: v.sexo,
        nacionalidad: v.nacionalidad,
        estadoCivil: v.estadoCivil,
      },
      datosContacto: { correo: t(v.correo).toLowerCase(), telefonoMovil: Number(v.telefono.replace(/\D/g, '')) },
      domicilio: {
        calle: t(v.calle),
        numeroExterior: t(v.numeroExterior),
        ...(t(v.numeroInterior) ? { numeroInterior: t(v.numeroInterior) } : {}),
        colonia: t(v.colonia),
        municipio: t(v.municipio),
        estado: t(v.estado),
        codigoPostal: v.codigoPostal,
        pais: 'MEXICO',
      },
      informacionLaboral: { ocupacion: t(v.ocupacion), empresa: t(v.empresa), rangoIngreso: v.rangoIngreso },
      loginCredenciales: { password: v.password },
    };
  }

  protected moneda(valor: number): string {
    return formatoMoneda(valor);
  }
}
