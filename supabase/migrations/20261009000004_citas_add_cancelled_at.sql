-- =============================================================
-- MIGRACIÓN DE REGISTRO: 20261009000004
-- Fecha: 2026-10-09
-- Descripción: Agrega columna cancelled_at a citas para registrar fecha exacta de cancelación
-- ESTADO: Cambio ya aplicado directamente en BD de producción.
-- Este archivo existe como registro oficial y para poder hacer rollback.
-- =============================================================

ALTER TABLE public.citas ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMPTZ;

-- Backfill: las citas ya canceladas no tienen fecha exacta, dejamos NULL.
-- Solo las cancelaciones futuras quedarán registradas.

-- =============================================================
-- ROLLBACK:
-- =============================================================
-- ALTER TABLE public.citas DROP COLUMN IF EXISTS cancelled_at;
-- =============================================================
