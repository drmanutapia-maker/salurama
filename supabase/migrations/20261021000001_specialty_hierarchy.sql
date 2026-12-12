-- Recuperada de producción (versión registrada 20261021064301). El archivo original no existía en el repo.

-- 1. Nuevas columnas
ALTER TABLE public.specialty_granular_mapping
  ADD COLUMN IF NOT EXISTS level      text        CHECK (level IN ('troncal', 'subespecialidad')),
  ADD COLUMN IF NOT EXISTS parent_id  uuid        REFERENCES public.specialty_granular_mapping(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS is_active  boolean     NOT NULL DEFAULT false;

-- 2. Troncales
UPDATE public.specialty_granular_mapping
SET is_active = true, level = 'troncal', parent_id = NULL
WHERE granular_name IN (
  'Anatomía Patológica',
  'Anestesiología',
  'Cirugía General',
  'Dermatología',
  'Ginecología y Obstetricia',
  'Imagenología Diagnóstica y Terapéutica',
  'Medicina de Urgencias',
  'Medicina Familiar',
  'Medicina Física y Rehabilitación',
  'Medicina Interna',
  'Oftalmología',
  'Otorrinolaringología',
  'Pediatría',
  'Psiquiatría',
  'Salud Pública',
  'Traumatología y Ortopedia',
  'Urología'
);

-- Medicina Interna
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Medicina Interna')
WHERE granular_name IN (
  'Alergología e Inmunología Clínica',
  'Cardiología',
  'Endocrinología',
  'Gastroenterología',
  'Genética Médica',
  'Geriatría',
  'Hematología',
  'Infectología',
  'Medicina Crítica',
  'Medicina del Trabajo',
  'Medicina Legal y Forense',
  'Nefrología',
  'Neumología',
  'Neurología',
  'Oncología Médica',
  'Reumatología'
);

-- Pediatría
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Pediatría')
WHERE granular_name IN (
  'Cardiología Pediátrica',
  'Endocrinología Pediátrica',
  'Gastroenterología Pediátrica',
  'Hematología Pediátrica',
  'Infectología Pediátrica',
  'Nefrología Pediátrica',
  'Neonatología',
  'Neumología Pediátrica',
  'Neurología Pediátrica',
  'Oncología Pediátrica',
  'Reumatología Pediátrica'
);

-- Cirugía General
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Cirugía General')
WHERE granular_name IN (
  'Angiología, Cirugía Vascular y Endovascular',
  'Cirugía Cardiaca',
  'Cirugía Cardiotorácica',
  'Cirugía de Cabeza y Cuello',
  'Cirugía de Tórax',
  'Cirugía Neurológica',
  'Cirugía Oncológica',
  'Cirugía Pediátrica',
  'Cirugía Plástica, Estética y Reconstructiva',
  'Coloproctología'
);

-- Anestesiología
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Anestesiología')
WHERE granular_name IN ('Anestesiología Pediátrica');

-- Otorrinolaringología
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Otorrinolaringología')
WHERE granular_name IN ('Audiología', 'Foniatría');

-- Ginecología y Obstetricia
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Ginecología y Obstetricia')
WHERE granular_name IN ('Ginecología Oncológica', 'Medicina Materno Fetal');

-- Imagenología Diagnóstica y Terapéutica
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Imagenología Diagnóstica y Terapéutica')
WHERE granular_name IN ('Medicina Nuclear e Imagen Molecular', 'Radiooncología', 'Radiología Intervencionista');

-- Anatomía Patológica
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Anatomía Patológica')
WHERE granular_name IN ('Patología Clínica');

-- Psiquiatría
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Psiquiatría')
WHERE granular_name IN ('Psiquiatría Infantil y de la Adolescencia');

-- Salud Pública
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Salud Pública')
WHERE granular_name IN ('Epidemiología');

-- Urología
UPDATE public.specialty_granular_mapping SET is_active = true, level = 'subespecialidad',
  parent_id = (SELECT id FROM public.specialty_granular_mapping WHERE granular_name = 'Urología')
WHERE granular_name IN ('Urología Pediátrica');

-- Índice GIN
CREATE INDEX IF NOT EXISTS idx_specialty_granular_name
  ON public.specialty_granular_mapping
  USING gin(to_tsvector('spanish', granular_name));
