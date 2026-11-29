-- Operaciones anteriores: toman la leyenda actual de su producto
UPDATE tb_transaccion_pago t
SET leyenda_producto = LEFT(p.legend, 2000)
FROM productos p
WHERE t.leyenda_producto IS NULL
  AND p.id_servicio = t.id_servicio
  AND p.id_producto = t.id_producto
  AND p.legend IS NOT NULL;
