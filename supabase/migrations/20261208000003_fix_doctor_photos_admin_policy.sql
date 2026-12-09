-- =============================================================
-- MIGRACIÓN DE REGISTRO: 20261208000003
-- Fecha: 2026-12-08
-- Descripción: Corregir política RLS "Admins full access to doctor-photos"
-- en storage.objects para que solo aplique a admins reales,
-- no a todos los usuarios autenticados.
--
-- ESTADO: Cambio ya aplicado directamente en BD de producción.
-- Este archivo existe como registro oficial y para poder hacer rollback.
--
-- PROBLEMA ORIGINAL:
-- La política solo verificaba bucket_id = 'doctor-photos', lo que permitía
-- a CUALQUIER usuario autenticado (no solo admins) modificar fotos de médicos.
--
-- SOLUCIÓN APLICADA:
-- Se agregó verificación real contra tabla public.admins.
-- =============================================================

-- Este bloque es idempotente: si ya está aplicado, no rompe nada.
DROP POLICY IF EXISTS "Admins full access to doctor-photos" ON storage.objects;

CREATE POLICY "Admins full access to doctor-photos"
ON storage.objects
FOR ALL
TO authenticated
USING (
  (bucket_id = 'doctor-photos'::text)
  AND (EXISTS (
    SELECT 1 FROM public.admins
    WHERE admins.user_id = auth.uid()
  ))
)
WITH CHECK (
  (bucket_id = 'doctor-photos'::text)
  AND (EXISTS (
    SELECT 1 FROM public.admins
    WHERE admins.user_id = auth.uid()
  ))
);

-- =============================================================
-- ROLLBACK (ejecutar manualmente si es necesario revertir):
-- =============================================================
-- DROP POLICY IF EXISTS "Admins full access to doctor-photos" ON storage.objects;
--
-- CREATE POLICY "Admins full access to doctor-photos"
-- ON storage.objects
-- FOR ALL
-- TO authenticated
-- USING (bucket_id = 'doctor-photos'::text)
-- WITH CHECK (bucket_id = 'doctor-photos'::text);
--
-- ADVERTENCIA: El rollback restaura la vulnerabilidad original.
-- Solo usar si hay una razón crítica y de inmediato investigar alternativa.
-- =============================================================
