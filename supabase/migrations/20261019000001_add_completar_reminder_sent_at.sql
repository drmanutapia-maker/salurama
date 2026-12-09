-- =============================================================
-- MIGRACIÓN DE REGISTRO: 20261019000001
-- Fecha: 2026-10-19
-- Descripción: Agrega columna completar_reminder_sent_at a citas
-- ESTADO: Cambio ya aplicado directamente en BD de producción.
-- Este archivo existe como registro oficial y para poder hacer rollback.
-- =============================================================

ALTER TABLE public.citas ADD COLUMN IF NOT EXISTS completar_reminder_sent_at TIMESTAMPTZ DEFAULT NULL;

-- =============================================================
-- ROLLBACK:
-- =============================================================
-- ALTER TABLE public.citas DROP COLUMN IF EXISTS completar_reminder_sent_at;
-- =============================================================
