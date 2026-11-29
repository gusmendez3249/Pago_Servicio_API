-- =====================================================================================================================
-- V21: El ingreso mensual se captura como rango de un catálogo y la ocupación sale de un catálogo (máx. 60 caracteres)
--
--   tb_cliente.rango_ingreso   código del rango (CatalogosPerfil.RANGOS_INGRESO); ingreso_mensual guarda su valor
--                              representativo para no romper reportes existentes.
--   tb_cliente.ocupacion       las nuevas altas usan el catálogo; el CHECK limita a 60 caracteres (NOT VALID: no toca
--                              los registros anteriores).
-- =====================================================================================================================

ALTER TABLE tb_cliente
    ADD COLUMN IF NOT EXISTS rango_ingreso VARCHAR(20);

ALTER TABLE tb_cliente
    ADD CONSTRAINT chk_cliente_ocupacion_60 CHECK (CHAR_LENGTH(ocupacion) <= 60) NOT VALID;
