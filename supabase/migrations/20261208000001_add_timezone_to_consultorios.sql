-- Paso 2: timezone dinámico por consultorio
-- Agrega columna timezone (IANA) a consultorios.
-- Los consultorios existentes defaultean a America/Mexico_City.
ALTER TABLE public.consultorios
  ADD COLUMN IF NOT EXISTS timezone text NOT NULL DEFAULT 'America/Mexico_City';

COMMENT ON COLUMN public.consultorios.timezone IS
  'IANA timezone del consultorio. Ej: America/Mexico_City, America/Hermosillo';
