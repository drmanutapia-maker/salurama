-- =============================================================
-- MIGRACIÓN DE REGISTRO: 20261009000001
-- Fecha: 2026-10-09
-- Descripción: Agrega columna nombre a pacientes y backfill desde citas
-- ESTADO: Cambio ya aplicado directamente en BD de producción.
-- Este archivo existe como registro oficial y para poder hacer rollback.
-- =============================================================

-- Agrega columna nombre a pacientes y la rellena desde la cita más reciente.
-- El trigger vincular_paciente_cita() la poblará en adelante al crear nuevos registros.

ALTER TABLE public.pacientes ADD COLUMN IF NOT EXISTS nombre TEXT;

UPDATE public.pacientes p
SET nombre = lower(trim((
  SELECT c.paciente_nombre
  FROM public.citas c
  WHERE c.paciente_id = p.id
  ORDER BY c.created_at DESC
  LIMIT 1
)));

-- =============================================================
-- ROLLBACK:
-- =============================================================
-- ALTER TABLE public.pacientes DROP COLUMN IF EXISTS nombre;
-- =============================================================
