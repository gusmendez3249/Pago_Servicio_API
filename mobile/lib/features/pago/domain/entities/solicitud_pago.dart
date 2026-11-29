/// Autorización del pago: contraseña + código de la app autenticadora. Existe
/// solo durante la llamada; nunca se guarda en el estado ni en almacenamiento.
class Autorizacion {
  const Autorizacion({required this.password, required this.codigo});

  final String password;
  final String codigo;
}

/// Datos para ejecutar un pago. Contiene la autorización: se construye al
/// enviar y se descarta.
class SolicitudPago {
  const SolicitudPago({
    required this.numCuenta,
    required this.idSer,
    required this.idProd,
    required this.monto,
    required this.esReferencia,
    required this.password,
    required this.codigoAutenticador,
    this.telefono,
    this.reference,
    this.idValidacion,
  });

  final String numCuenta;
  final int idSer;
  final int idProd;
  final double monto;
  final bool esReferencia;
  final String password;
  final String codigoAutenticador;
  final String? telefono;
  final String? reference;
  final String? idValidacion;
}
