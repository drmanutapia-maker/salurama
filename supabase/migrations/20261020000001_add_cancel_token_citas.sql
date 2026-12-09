-- =============================================================
-- MIGRACIÓN DE REGISTRO: 20261020000001
-- Fecha: 2026-10-20
-- Descripción: Agrega columna cancel_token (text) a citas con índice único parcial
-- ESTADO: Cambio ya aplicado directamente en BD de producción.
-- Este archivo existe como registro oficial y para poder hacer rollback.
-- =============================================================

ALTER TABLE public.citas ADD COLUMN IF NOT EXISTS cancel_token TEXT DEFAULT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS citas_cancel_token_idx ON public.citas(cancel_token) WHERE cancel_token IS NOT NULL;

-- =============================================================
-- ROLLBACK:
-- =============================================================
-- DROP INDEX IF EXISTS citas_cancel_token_idx;
-- ALTER TABLE public.citas DROP COLUMN IF EXISTS cancel_token;
-- =============================================================
