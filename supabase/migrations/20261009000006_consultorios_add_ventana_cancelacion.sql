-- =============================================================
-- MIGRACIÓN DE REGISTRO: 20261009000006
-- Fecha: 2026-10-09
-- Descripción: Agrega columna ventana_cancelacion_horas a consultorios (default 24h)
-- ESTADO: Cambio ya aplicado directamente en BD de producción.
-- Este archivo existe como registro oficial y para poder hacer rollback.
-- =============================================================

ALTER TABLE public.consultorios ADD COLUMN IF NOT EXISTS ventana_cancelacion_horas INT NOT NULL DEFAULT 24;

-- =============================================================
-- ROLLBACK:
-- =============================================================
-- ALTER TABLE public.consultorios DROP COLUMN IF EXISTS ventana_cancelacion_horas;
-- =============================================================
