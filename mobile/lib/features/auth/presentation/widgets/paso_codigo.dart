import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../shared/entrada/entrada.dart';
import '../../../../shared/widgets/banner_mensaje.dart';
import '../../../../shared/widgets/enlace.dart';
import '../../domain/entities/segundo_factor.dart';
import '../providers/login_controller.dart';

/// Segundo paso del inicio de sesión: código de 6 dígitos de la app
/// autenticadora. La primera vez muestra el QR y la clave para darla de alta.
class PasoCodigo extends ConsumerStatefulWidget {
  const PasoCodigo({super.key, required this.factor});

  final SegundoFactor factor;

  @override
  ConsumerState<PasoCodigo> createState() => _PasoCodigoState();
}

class _PasoCodigoState extends ConsumerState<PasoCodigo> {
  final _codigoCtrl = TextEditingController();
  bool _tocado = false;
  bool _copiada = false;

  @override
  void dispose() {
    _codigoCtrl.dispose();
    super.dispose();
  }

  /// Error en vivo: aparece en cuanto se escribe algo que no son 6 dígitos.
  String? get _errorCodigo {
    if (!_tocado) return null;
    final v = _codigoCtrl.text;
    if (v.isEmpty) return 'Escribe el código que muestra tu app.';
    return RegExp(r'^[0-9]{6}$').hasMatch(v)
        ? null
        : 'El código tiene 6 dígitos.';
  }

  Future<void> _verificar() async {
    setState(() => _tocado = true);
    if (_errorCodigo != null) return;
    final codigo = _codigoCtrl.text;
    _codigoCtrl.clear();
    setState(() => _tocado = false);
    await ref.read(loginControllerProvider.notifier).verificarCodigo(codigo);
  }

  void _alEscribir(String valor) {
    ref.read(loginControllerProvider.notifier).limpiarAvisoCodigo();
    setState(() => _tocado = true);
    // Con los 6 dígitos completos se verifica solo
    if (RegExp(r'^[0-9]{6}$').hasMatch(valor)) _verificar();
  }

  Future<void> _copiarClave(String secreto) async {
    await Clipboard.setData(ClipboardData(text: secreto));
    if (!mounted) return;
    setState(() => _copiada = true);
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _copiada = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(loginControllerProvider);
    final colores = ColoresApp.de(context);
    final alta = widget.factor.alta;
    final verificando = estado.verificando;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (alta != null) ...[
          const _Instruccion(
            numero: 1,
            texto: 'Instala Google Authenticator o Microsoft Authenticator '
                'en tu teléfono.',
          ),
          const SizedBox(height: Esp.x2),
          const _Instruccion(
            numero: 2,
            texto: 'En la app, agrega una cuenta y escanea este código.',
          ),
          const SizedBox(height: Esp.x4),
          Align(
            alignment: Alignment.centerLeft,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: colores.linea),
              ),
              child: Image.memory(
                alta.qrPng,
                width: 200,
                height: 200,
                filterQuality: FilterQuality.none,
                semanticLabel:
                    'Código QR para agregar BanGus a tu app autenticadora',
              ),
            ),
          ),
          const SizedBox(height: Esp.x4),
          Text(
            '¿No puedes escanearlo? Escribe esta clave en la app:',
            style: estiloTexto(
              tamano: Escala.s14,
              color: colores.textoSecundario,
            ),
          ),
          const SizedBox(height: Esp.x1),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Esp.x3,
            children: [
              SelectableText(
                _agrupar(alta.secreto),
                key: const ValueKey('login-clave'),
                style: estiloTexto(
                  tamano: Escala.s16,
                  peso: FontWeight.w600,
                  color: colores.texto,
                  espaciado: 0.6,
                ),
              ),
              Enlace(
                texto: _copiada ? 'Copiada' : 'Copiar',
                alTocar: () => _copiarClave(alta.secreto),
              ),
            ],
          ),
          const SizedBox(height: Esp.x6),
        ],
        TextField(
          key: const ValueKey('login-codigo'),
          controller: _codigoCtrl,
          enabled: !verificando,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: Entrada.digitos.formatos(maximo: 6),
          style: estiloTexto(
            tamano: Escala.s28,
            peso: FontWeight.w600,
            color: colores.texto,
            espaciado: 8,
            cifras: true,
          ),
          decoration: InputDecoration(
            labelText: 'Código de 6 dígitos',
            helperText: 'El código cambia cada 30 segundos.',
            errorText: _errorCodigo,
          ),
          onChanged: _alEscribir,
          onSubmitted: (_) => verificando ? null : _verificar(),
        ),
        const SizedBox(height: Esp.x6),
        if (estado.mensaje != null) ...[
          BannerMensaje(tipo: TipoBanner.error, mensaje: estado.mensaje!),
          const SizedBox(height: Esp.x4),
        ],
        FilledButton(
          onPressed: verificando ? null : _verificar,
          child: verificando
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: Medidas.giro,
                      width: Medidas.giro,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colores.textoSecundario,
                      ),
                    ),
                    const SizedBox(width: Esp.x3),
                    const Flexible(child: Text('Verificando…')),
                  ],
                )
              : const Text('Verificar e ingresar'),
        ),
        const SizedBox(height: Esp.x6),
        Align(
          alignment: Alignment.centerLeft,
          child: Enlace(
            texto: 'Volver a escribir la contraseña',
            alTocar: verificando
                ? () {}
                : () => ref.read(loginControllerProvider.notifier).reiniciar(),
          ),
        ),
      ],
    );
  }

  /// Clave en grupos de 4 para escribirla a mano sin errores.
  static String _agrupar(String secreto) =>
      secreto.replaceAllMapped(RegExp(r'.{4}'), (m) => '${m.group(0)} ').trim();
}

class _Instruccion extends StatelessWidget {
  const _Instruccion({required this.numero, required this.texto});

  final int numero;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final colores = ColoresApp.de(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          child: Text(
            '$numero.',
            style: estiloTexto(
              tamano: Escala.s14,
              peso: FontWeight.w600,
              color: colores.texto,
            ),
          ),
        ),
        Expanded(
          child: Text(
            texto,
            style: estiloTexto(
              tamano: Escala.s14,
              altura: 1.4,
              color: colores.textoSecundario,
            ),
          ),
        ),
      ],
    );
  }
}
