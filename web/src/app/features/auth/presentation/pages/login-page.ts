import { Entrada } from '../../../../shared/entrada/entrada.directive';
import { ChangeDetectionStrategy, Component, ElementRef, effect, inject, signal, viewChild } from '@angular/core';
import { FormControl, FormGroup, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { inicioDe } from '../../../../core/guards/auth.guard';
import { SessionStore } from '../../../../core/session/session-store';
import { validadoresPassword, validadoresUsuario } from '../components/validadores-login';
import { Banner } from '../../../../shared/ui/banner/banner';
import { Icono } from '../../../../shared/ui/icono/icono';
import { Logotipo } from '../../../../shared/ui/logotipo/logotipo';
import { AuthStore } from '../store/auth.store';

@Component({
  selector: 'app-login-page',
  imports: [Banner, ReactiveFormsModule, Icono, Logotipo, RouterLink, Entrada],
  templateUrl: './login-page.html',
  styleUrl: './login-page.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class LoginPage {
  protected readonly store = inject(AuthStore);
  protected readonly sesion = inject(SessionStore);
  private readonly router = inject(Router);

  /** Mostrar u ocultar la contraseña (solo presentación). */
  protected readonly verPassword = signal(false);

  protected readonly formulario = new FormGroup({
    username: new FormControl('', { nonNullable: true, validators: validadoresUsuario }),
    password: new FormControl('', { nonNullable: true, validators: validadoresPassword }),
  });

  /** Segundo paso: código de 6 dígitos de la app autenticadora. */
  protected readonly formularioCodigo = new FormGroup({
    codigo: new FormControl('', {
      nonNullable: true,
      validators: [Validators.required, Validators.pattern(/^[0-9]{6}$/)],
    }),
  });

  protected readonly claveCopiada = signal(false);
  private readonly campoCodigo = viewChild<ElementRef<HTMLInputElement>>('campoCodigo');

  constructor() {
    // Al pasar al segundo paso el foco va directo al campo del código
    effect(() => {
      if (this.store.segundoFactor()) {
        queueMicrotask(() => this.campoCodigo()?.nativeElement.focus());
      }
    });
  }

  protected get codigo() {
    return this.formularioCodigo.controls.codigo;
  }

  /** Error en vivo del código: aparece en cuanto se escribe algo que no son 6 dígitos. */
  protected mensajeCodigoCampo(): string | null {
    if (!this.codigo.dirty && !this.codigo.touched) return null;
    if (this.codigo.errors?.['required']) return 'Escribe el código que muestra tu app.';
    if (this.codigo.errors?.['pattern']) return 'El código tiene 6 dígitos.';
    return null;
  }

  /** Clave en grupos de 4 para copiarla a mano sin errores. */
  protected claveAgrupada(secreto: string): string {
    return secreto.replace(/(.{4})/g, '$1 ').trim();
  }

  protected async copiarClave(secreto: string): Promise<void> {
    try {
      await navigator.clipboard.writeText(secreto);
      this.claveCopiada.set(true);
      setTimeout(() => this.claveCopiada.set(false), 2500);
    } catch {
      // Sin permiso de portapapeles: la clave sigue visible para escribirla a mano
    }
  }

  /** Con los 6 dígitos completos se verifica solo, sin tener que pulsar el botón. */
  protected alEscribirCodigo(): void {
    if (this.store.mensajeError()) this.store.mensajeError.set(null);
    if (/^[0-9]{6}$/.test(this.codigo.value)) {
      void this.verificar();
    }
  }

  protected async verificar(): Promise<void> {
    if (this.store.estado() === 'verificando') return;
    if (this.formularioCodigo.invalid) {
      this.formularioCodigo.markAllAsTouched();
      return;
    }
    const exito = await this.store.verificarCodigo(this.codigo.value);
    this.codigo.reset('');
    if (exito) {
      await this.router.navigate([inicioDe(this.sesion.rol())]);
    } else {
      this.campoCodigo()?.nativeElement.focus();
    }
  }

  protected volver(): void {
    this.codigo.reset('');
    this.store.volverAContrasena();
  }

  protected get username() {
    return this.formulario.controls.username;
  }

  protected get password() {
    return this.formulario.controls.password;
  }

  protected mensajeUsuario(): string | null {
    const rechazado = this.store.erroresCampo()['username'];
    if (rechazado) return rechazado;
    if (!this.username.touched || !this.username.errors) return null;
    const e = this.username.errors;
    if (e['required']) return 'Ingresa tu usuario.';
    if (e['minlength']) return 'El usuario debe tener al menos 3 caracteres.';
    if (e['maxlength']) return 'El usuario no puede superar 50 caracteres.';
    return 'Usa solo letras, números, punto, guion y guion bajo.';
  }

  protected mensajePassword(): string | null {
    const rechazado = this.store.erroresCampo()['password'];
    if (rechazado) return rechazado;
    if (!this.password.touched || !this.password.errors) return null;
    const e = this.password.errors;
    if (e['required']) return 'Ingresa tu contraseña.';
    if (e['minlength']) return 'La contraseña debe tener al menos 8 caracteres.';
    return 'La contraseña no puede superar 72 caracteres.';
  }

  protected async enviar(): Promise<void> {
    if (this.store.estado() === 'cargando') return;
    this.sesion.aviso.set(null);
    if (this.formulario.invalid) {
      this.formulario.markAllAsTouched();
      return;
    }

    // Con la contraseña correcta se pasa al segundo paso (código de la app autenticadora)
    await this.store.iniciarSesion(this.formulario.getRawValue());
    this.password.reset('');
  }
}
