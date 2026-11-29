-- =====================================================================================================================
-- V20: Segundo factor con app autenticadora (TOTP) en lugar del PIN, y nombres más flexibles
--
--   tb_cliente
--     - Se eliminan pin, pin_intentos_fallidos y pin_bloqueado_hasta: el PIN deja de existir.
--     - tercer_nombre (opcional) junto a segundo_nombre.
--     - Nombres de 2 a 62 caracteres; apellidos de 3 a 60 (límite del apellido en el registro del SAT).
--   tb_usuario_login
--     - totp_secreto: secreto TOTP CIFRADO con AES-256-GCM (nunca en claro).
--     - totp_activo: el usuario ya confirmó su app autenticadora con un código válido.
--     - totp_ultimo_paso: último intervalo de 30 s aceptado; impide reutilizar el mismo código.
--     - desafio_*: segundo paso del inicio de sesión (solo se guarda el SHA-256 del desafío).
--     - autorizacion_*: intentos fallidos al autorizar pagos (contraseña + código) y bloqueo temporal.
--   tb_domicilio
--     - La calle admite hasta 60 caracteres (la columna conserva su tamaño; la regla vive en el API y en el CHECK).
-- =====================================================================================================================

ALTER TABLE tb_cliente
    DROP COLUMN IF EXISTS pin,
    DROP COLUMN IF EXISTS pin_intentos_fallidos,
    DROP COLUMN IF EXISTS pin_bloqueado_hasta;

ALTER TABLE tb_cliente
    ALTER COLUMN nombre           TYPE VARCHAR(62),
    ALTER COLUMN segundo_nombre   TYPE VARCHAR(62),
    ALTER COLUMN apellido_paterno TYPE VARCHAR(60),
    ALTER COLUMN apellido_materno TYPE VARCHAR(60),
    ADD COLUMN IF NOT EXISTS tercer_nombre VARCHAR(62);

ALTER TABLE tb_cliente
    DROP CONSTRAINT IF EXISTS chk_cliente_nombre,
    DROP CONSTRAINT IF EXISTS chk_cliente_segundo_nom,
    DROP CONSTRAINT IF EXISTS chk_cliente_ap_paterno,
    DROP CONSTRAINT IF EXISTS chk_cliente_ap_materno;

ALTER TABLE tb_cliente
    ADD CONSTRAINT chk_cliente_nombre      CHECK (CHAR_LENGTH(nombre) BETWEEN 2 AND 62) NOT VALID,
    ADD CONSTRAINT chk_cliente_segundo_nom CHECK (segundo_nombre IS NULL OR CHAR_LENGTH(segundo_nombre) BETWEEN 2 AND 62) NOT VALID,
    ADD CONSTRAINT chk_cliente_tercer_nom  CHECK (tercer_nombre IS NULL OR CHAR_LENGTH(tercer_nombre) BETWEEN 2 AND 62),
    ADD CONSTRAINT chk_cliente_ap_paterno  CHECK (CHAR_LENGTH(apellido_paterno) BETWEEN 3 AND 60) NOT VALID,
    ADD CONSTRAINT chk_cliente_ap_materno  CHECK (CHAR_LENGTH(apellido_materno) BETWEEN 3 AND 60) NOT VALID;

ALTER TABLE tb_domicilio
    ADD CONSTRAINT chk_domicilio_calle_60 CHECK (CHAR_LENGTH(calle) <= 60) NOT VALID;

ALTER TABLE tb_usuario_login
    ADD COLUMN IF NOT EXISTS totp_secreto                 VARCHAR(255),
    ADD COLUMN IF NOT EXISTS totp_activo                  BOOLEAN  NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS totp_ultimo_paso             BIGINT,
    ADD COLUMN IF NOT EXISTS desafio_hash                 VARCHAR(64),
    ADD COLUMN IF NOT EXISTS desafio_expira               TIMESTAMP,
    ADD COLUMN IF NOT EXISTS desafio_intentos             INTEGER  NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS autorizacion_intentos        INTEGER  NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS autorizacion_bloqueada_hasta TIMESTAMP;

CREATE UNIQUE INDEX IF NOT EXISTS ux_usuario_login_desafio ON tb_usuario_login (desafio_hash) WHERE desafio_hash IS NOT NULL;
