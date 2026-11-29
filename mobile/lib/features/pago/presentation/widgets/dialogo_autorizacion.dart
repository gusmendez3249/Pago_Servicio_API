import 'package:flutter/material.dart';

import '../../../../core/config/app_theme.dart';
import '../../../../shared/entrada/entrada.dart';
import '../../../catalogo/domain/utils/formato_catalogo.dart';
import '../../domain/entities/solicitud_pago.dart';
import '../../domain/utils/reglas_pago.dart';
import '../textos_pago.dart';

/// Hoja inferior de confirmación: contraseña + código de 6 dígitos de la app
/// autenticadora. Devuelve la [Autorizacion], o null si se cancela. Ambos datos
/// solo existen en los campos y en este valor de retorno.
Future<Autorizacion?> mostrarDialogoAutorizacion(
  BuildContext context, {
  required double total,
  String? aviso,
}) {
  return showModalBottomSheet<Autorizacion>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DialogoAutorizacion(total: total, aviso: aviso),
  );
}

class DialogoAutorizacion extends StatefulWidget {
  const DialogoAutorizacion({super.key, required this.total, this.aviso});

  final double total;
  final String? aviso;

  @override
  State<DialogoAutorizacion> createState() => _DialogoAutorizacionState();
}

class _DialogoAutorizacionState extends State<DialogoAutorizacion> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _codigo = TextEditingController();
  bool _passwordTocada = false;
  bool _codigoTocado = false;
  bool _verPassword = false;

  @override
  void dispose() {
    _password.clear();
    _codigo.clear();
    _password.dispose();
    _codigo.dispose();
    super.dispose();
  }

  bool get _completo =>
      passwordAutorizacionValida(_password.text) &&
      codigoAutenticadorValido(_codigo.text);

  /// Errores en vivo: aparecen mientras se escribe, nunca antes de empezar.
  String? get _errorPassword => _passwordTocada && _password.text.isEmpty
      ? TextosPago.escribePassword
      : null;

  String? get _errorCodigo {
    if (!_codigoTocado || _codigo.text.isEmpty) return null;
    return codigoAutenticadorValido(_codigo.text)
        ? null
        : TextosPago.codigoSeisDigitos;
  }

  void _confirmar() {
    setState(() {
      _passwordTocada = true;
      _codigoTocado = true;
    });
    if (!_completo) return;
    final autorizacion =
        Autorizacion(password: _password.text, codigo: _codigo.text);
    // Los campos se limpian en cada intento.
    _password.clear();
    _codigo.clear();
    Navigator.of(context).pop(autorizacion);
  }

  void _cancelar() {
    _password.clear();
    _codigo.clear();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final aviso = widget.aviso;
    final total = formatearMoneda(widget.total);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Esp.x6,
            Esp.x3,
            Esp.x6,
            Esp.x4,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Esp.x3),
              Semantics(
                header: true,
                child: Text(
                  TextosPago.confirmaTuPago,
                  style: tema.textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: Esp.x4),
              Text(
                TextosPago.vasAPagar,
                style: tema.textTheme.bodyMedium?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                total,
                style: estiloImporte(
                  tamano: Escala.s40,
                  color: tema.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: Esp.x6),
              TextField(
                key: const ValueKey('pago-password'),
                controller: _password,
                autofocus: true,
                obscureText: !_verPassword,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                inputFormatters: Entrada.password.formatos(),
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() => _passwordTocada = true),
                decoration: InputDecoration(
                  labelText: TextosPago.passwordEtiqueta,
                  errorText: _errorPassword,
                  suffixIcon: IconButton(
                    tooltip: _verPassword
                        ? 'Ocultar contraseña'
                        : 'Mostrar contraseña',
                    icon: Icon(
                      _verPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _verPassword = !_verPassword),
                  ),
                ),
              ),
              const SizedBox(height: Esp.x4),
              TextField(
                key: const ValueKey('pago-codigo'),
                controller: _codigo,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: Entrada.digitos.formatos(maximo: 6),
                autocorrect: false,
                enableSuggestions: false,
                textAlign: TextAlign.center,
                style: estiloTexto(
                  tamano: Escala.s28,
                  peso: FontWeight.w600,
                  color: tema.colorScheme.onSurface,
                  cifras: true,
                  espaciado: 8,
                ),
                onChanged: (_) => setState(() => _codigoTocado = true),
                onSubmitted: (_) => _confirmar(),
                decoration: InputDecoration(
                  labelText: TextosPago.codigoEtiqueta,
                  // Igual que la web: el aviso de autorización va junto al código.
                  errorText: aviso ?? _errorCodigo,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: Esp.x6),
              FilledButton(
                onPressed: _completo ? _confirmar : null,
                child: const Text(TextosPago.confirmarPago),
              ),
              const SizedBox(height: Esp.x3),
              OutlinedButton(
                onPressed: _cancelar,
                child: const Text(TextosPago.cancelar),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
