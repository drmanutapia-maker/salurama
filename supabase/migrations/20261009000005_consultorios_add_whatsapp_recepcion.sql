-- =============================================================
-- MIGRACIÓN DE REGISTRO: 20261009000005
-- Fecha: 2026-10-09
-- Descripción: Agrega columna whatsapp_recepcion a consultorios
-- ESTADO: Cambio ya aplicado directamente en BD de producción.
-- Este archivo existe como registro oficial y para poder hacer rollback.
-- =============================================================

ALTER TABLE public.consultorios ADD COLUMN IF NOT EXISTS whatsapp_recepcion TEXT;

-- =============================================================
-- ROLLBACK:
-- =============================================================
-- ALTER TABLE public.consultorios DROP COLUMN IF EXISTS whatsapp_recepcion;
-- =============================================================
