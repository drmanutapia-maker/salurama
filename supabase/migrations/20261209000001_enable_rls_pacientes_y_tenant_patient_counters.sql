-- Producción ya tiene RLS activado a mano en estas dos tablas.
-- Esta migración solo alinea el repo con el estado real de producción.
-- ENABLE ROW LEVEL SECURITY es idempotente: no hace nada si ya estaba activo.
ALTER TABLE public.pacientes ENABLE ROW LEVEL SECURITY;
ALTER TABLE hema.tenant_patient_counters ENABLE ROW LEVEL SECURITY;
