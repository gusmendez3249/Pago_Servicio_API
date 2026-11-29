-- Comprobante de una operación rechazada: número de autorización que devolvió Gesto Pago (p. ej. -1) y la leyenda
-- del producto (a dónde reclamar) tal como estaba en el catálogo al momento del pago.
ALTER TABLE tb_transaccion_pago ADD COLUMN IF NOT EXISTS num_autorizacion VARCHAR(30);
ALTER TABLE tb_transaccion_pago ADD COLUMN IF NOT EXISTS leyenda_producto VARCHAR(2000);
