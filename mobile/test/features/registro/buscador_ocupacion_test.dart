import 'package:flutter_test/flutter_test.dart';
import 'package:gesto_pago_mobile/features/registro/presentation/buscador_ocupacion.dart';
import 'package:gesto_pago_mobile/shared/entrada/entrada.dart';

void main() {
  const catalogo = ['Abogado', 'Médico general', 'Contador', 'Técnico médico'];

  test('filtra sin importar acentos y pone primero lo que empieza igual', () {
    expect(filtrarCatalogo(catalogo, 'medi'), ['Médico general', 'Técnico médico']);
    expect(filtrarCatalogo(catalogo, 'TEC'), ['Técnico médico']);
    expect(filtrarCatalogo(catalogo, 'xyz'), isEmpty);
    expect(filtrarCatalogo(catalogo, '', maximo: 2), ['Abogado', 'Médico general']);
  });

  test('solo acepta opciones del catálogo, escritas como en el catálogo', () {
    expect(opcionDelCatalogo(catalogo, 'medico GENERAL'), 'Médico general');
    expect(opcionDelCatalogo(catalogo, 'Médico'), isNull);
  });

  test('el celular quita +52, 52, +52 1 y 044/045 y se agrupa 3-3-4', () {
    for (final pegado in [
      '+52 418 123 4567',
      '524181234567',
      '+52 1 418 123 4567',
      '0444181234567',
      '(418) 123-4567',
    ]) {
      expect(limpiarEntrada(Entrada.telefono, pegado), '418 123 4567',
          reason: pegado);
    }
  });
}
