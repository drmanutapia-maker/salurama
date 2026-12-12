-- =============================================================================
-- MIGRACIÓN BASE: 20260601000000_base_schema.sql
--
-- Propósito: crear las 29 tablas de producción que no tienen CREATE TABLE
-- en ninguna migración preexistente del repo (diagnóstico 2026-12-08).
-- Sin este archivo, la primera migración real (20260611000001) falla con
-- "relation public.subscriptions does not exist" en una base vacía.
--
-- REGLAS DE CONSTRUCCIÓN
-- ─────────────────────────────────────────────────────────────────────────
-- 1. Cada tabla se deja en el estado ANTERIOR a las alteraciones que las
--    migraciones posteriores le hacen. Así el replay completo (base + 147
--    migraciones) produce el mismo estado final que producción.
--
-- 2. Para columnas añadidas con ADD COLUMN IF NOT EXISTS se pueden incluir
--    aquí sin riesgo (la migración posterior las salta).
--
-- 3. Para columnas añadidas SIN IF NOT EXISTS se omiten aquí para que la
--    migración correspondiente las cree sin fallo.
--
-- 4. Columnas que después se eliminan (DROP COLUMN IF EXISTS) se incluyen
--    aquí para que el DROP encuentre algo que borrar.
--
-- 5. Constraints añadidos SIN IF NOT EXISTS se omiten aquí.
--
-- 6. FK a tablas creadas por migraciones posteriores se omiten aquí.
--    Se anotan las migraciones que los añaden.
--
-- 7. Triggers NO se crean aquí: sus funciones viven en migraciones
--    posteriores (o en producción sin archivo de registro).
--
-- FUENTE: consultas directas a producción pwcdwxhfypaxvtqydzcg
--         el 2026-12-08 (READ-ONLY, sin DDL sobre producción).
--
-- Columnas COMPROBADAS: todas verificadas con consulta a
--   information_schema.columns + pg_indexes + pg_constraint.
-- Excepciones INFERIDAS se anotan por columna.
-- =============================================================================

-- Permisos por defecto de public, iguales a produccion (medido 2026-12-10).
-- El stack local actual no los otorga completos. Se cierran en el paso 2 con una migracion nueva.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON FUNCTIONS TO anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES TO anon, authenticated, service_role;

-- ═══════════════════════════════════════════════════════════════
-- 1. public.users
-- Sin FK. No tiene migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.users (
  id         uuid NOT NULL DEFAULT gen_random_uuid(),
  email      text NOT NULL,
  role       text NULL DEFAULT 'patient'::text,
  created_at timestamptz NOT NULL DEFAULT timezone('utc'::text, now()),
  CONSTRAINT users_pkey PRIMARY KEY (id),
  CONSTRAINT users_email_key UNIQUE (email)
);
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════
-- 2. public.doctors
-- FK → auth.users (referencia cruzada de schema).
--
-- OMITIDAS (añadidas SIN IF NOT EXISTS por migraciones posteriores):
--   • linkedin_url        → 20260930000001
--   • factura_disponible  → 20260930000003
--   • clinic_phone_visible → 20261002000002 (y se borra en 20261016000001)
--
-- INCLUIDAS aunque no estén en producción actual:
--   • specialty_council text NULL  → se elimina en 20260722000005
--   • colonia, street, cp          → en producción ahora; 20261016000001
--                                    (aún no aplicada a prod) ya NO las
--                                    elimina (app/api/registro-medico/
--                                    route.ts:124,127,128 todavía las usa)
--
-- payment_methods: tipo original TEXT [INFERIDO]; migración 20260930000002
--   lo cambia a text[].
-- professional_title: NULL aquí; migración 20260717102709 borra default,
--   20260717103816 pone NOT NULL.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctors (
  id                            uuid NOT NULL DEFAULT gen_random_uuid(),
  created_at                    timestamptz NOT NULL DEFAULT timezone('utc'::text, now()),
  full_name                     text NOT NULL,
  specialty                     text NOT NULL,
  professional_license          text NULL,
  license_verified              boolean NULL DEFAULT false,
  address                       text NULL,
  consultation_price            numeric NULL,
  description                   text NULL,
  photo_url                     text NULL,
  phone                         text NULL,
  email                         text NULL,
  is_active                     boolean NULL DEFAULT true,
  whatsapp                      text NULL,
  gender                        text NULL,
  languages                     text[] NULL DEFAULT '{}'::text[],
  hospital_affiliation          text NULL,
  years_experience              integer NULL,
  education                     text NULL,
  schedule                      text NULL,
  rating_avg                    numeric NULL DEFAULT 0,
  rating_count                  integer NULL DEFAULT 0,
  profile_views                 integer NULL DEFAULT 0,
  slug                          text NOT NULL,
  verification_status           text NULL DEFAULT 'pendiente'::text
    CHECK (verification_status IN ('pendiente','verificado','revision_manual','rechazado')),
  symptoms                      text NULL,
  insurance_accepted            text NULL,
  availability                  jsonb NULL DEFAULT '[]'::jsonb,
  specialty_council_url         text NULL,
  license_issue_date            date NULL,
  sub_specialty                 text NULL,
  license_visible               boolean NULL DEFAULT false,
  review_status                 text NULL DEFAULT 'pendiente'::text,
  admin_notes                   text NULL,
  last_reviewed_at              timestamptz NULL,
  last_reviewed_by              text NULL,
  atiende_ninos                 boolean NULL DEFAULT false,
  about_me                      text NULL,
  website_url                   text NULL,
  price_list                    text NULL,
  payment_methods               text NULL,          -- cambia a text[] en 20260930000002
  office_materials              text NULL,
  patient_age_range             text NULL,
  access_info                   text NULL,
  additional_info               text NULL,
  consultation_price_general    numeric NULL,
  consultation_price_followup   numeric NULL,
  consultation_price_first_time numeric NULL,
  accepts_insurance             boolean NULL DEFAULT false,
  insurance_names               text[] NULL DEFAULT '{}'::text[],
  available_days                text[] NULL DEFAULT '{}'::text[],
  schedule_start                time NULL,
  schedule_end                  time NULL,
  first_visit_requirements      text NULL,
  min_patient_age               integer NULL,
  max_patient_age               integer NULL,
  best_contact_time             text NULL,
  whatsapp_available            boolean NULL DEFAULT false,
  cancellation_policy           text NULL,
  next_available_date           date NULL,
  availability_status           text NULL DEFAULT 'Agenda abierta'::text,
  availability_hours            text NULL,
  availability_schedule         jsonb NULL,
  whatsapp_phone                text NULL,
  location_city_id              text NULL,
  horario                       jsonb NULL DEFAULT '{
    "lunes":    {"fin": "18:00", "activo": true,  "inicio": "09:00"},
    "martes":   {"fin": "18:00", "activo": true,  "inicio": "09:00"},
    "miercoles":{"fin": "18:00", "activo": true,  "inicio": "09:00"},
    "jueves":   {"fin": "18:00", "activo": true,  "inicio": "09:00"},
    "viernes":  {"fin": "18:00", "activo": true,  "inicio": "09:00"},
    "sabado":   {"fin": "14:00", "activo": false, "inicio": "09:00"},
    "domingo":  {"fin": "14:00", "activo": false, "inicio": "09:00"}
  }'::jsonb,
  duracion_cita_minutos         integer NULL DEFAULT 30,
  user_id                       uuid NULL REFERENCES auth.users(id),
  updated_at                    timestamptz NULL DEFAULT now(),
  license_not_current           boolean NULL DEFAULT false,
  display_name                  text NULL,
  professional_title            text NULL,           -- NOT NULL lo pone 20260717103816
  facebook_url                  text NULL,
  instagram_url                 text NULL,
  tiktok_url                    text NULL,
  x_url                         text NULL,
  estado                        text NULL,
  ciudad                        text NULL,
  -- IF NOT EXISTS migrations (safe to include): ───────────────────────────────
  pricing_tier                  text NOT NULL DEFAULT 'gratis'::text
    CHECK (pricing_tier IN ('gratis','349','799','1999')),          -- 20260711064453
  stripe_customer_id            text NULL UNIQUE,                   -- 20260713000001
  stripe_subscription_id        text NULL,                          -- 20260713000001
  pricing_period                text NULL
    CHECK (pricing_period IN ('monthly','annual')),                 -- 20260713000001
  cofepris_aviso_numero         text NULL,                          -- 20260719000003
  cofepris_acuse_url            text NULL,                          -- 20260719000003
  cofepris_aviso_fecha          date NULL,                          -- 20260719000003
  has_aviso_funcionamiento      boolean NULL,                       -- 20260719000003
  webauthn_banner_declined      boolean NOT NULL DEFAULT false,     -- 20260813000001
  webauthn_migrado_dispositivo  boolean NOT NULL DEFAULT false,     -- 20260814000001
  pwa_banner_shown              boolean NOT NULL DEFAULT false,     -- 20260821000002
  cofepris_banner_declined      boolean NOT NULL DEFAULT false,     -- 20260916000001
  is_founding_member            boolean NULL DEFAULT false,         -- 20261016000003
  -- Columnas en producción actual que 20261016000001 (no aplicada) ya NO elimina:
  colonia                       text NULL,
  street                        text NULL,
  cp                            text NULL,
  -- Columna eliminada por 20260722000005; debe estar en base para ese DROP:
  specialty_council             text NULL,                          -- [INFERIDO: text NULL]
  -- Columnas que existían cuando 20261005000001 migró datos a consultorios;
  -- producción las eliminó a mano sin dejar migración (caso a):
  clinic_name                   text NULL,
  clinic_type                   text NULL,
  ext_number                    text NULL,
  int_number                    text NULL,
  floor                         text NULL,
  clinic_formatted_address      text NULL,
  clinic_address                text NULL,
  clinic_lat                    numeric NULL,
  clinic_lng                    numeric NULL,
  clinic_phone                  text NULL,
  clinic_phone_visible          boolean NULL DEFAULT false,
  wheelchair_accessible         boolean NULL DEFAULT false,
  has_elevator                  boolean NULL DEFAULT false,
  has_parking                   boolean NULL DEFAULT false,
  public_transport_nearby       boolean NULL DEFAULT false,
  clinic_addresses              jsonb NULL,
  latitude                      numeric NULL,
  longitude                     numeric NULL,

  CONSTRAINT doctors_pkey PRIMARY KEY (id),
  CONSTRAINT doctors_slug_unique UNIQUE (slug),
  CONSTRAINT doctors_stripe_customer_id_key UNIQUE (stripe_customer_id)
);
ALTER TABLE public.doctors ENABLE ROW LEVEL SECURITY;

-- FK de doctors.user_id ya incluida inline arriba como REFERENCES auth.users(id).
-- Índices no presentes en ninguna migración (todos de producción original):
CREATE INDEX IF NOT EXISTS idx_doctors_specialty     ON public.doctors(specialty);
CREATE INDEX IF NOT EXISTS idx_doctors_created       ON public.doctors(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_doctors_review_status ON public.doctors(review_status);
CREATE INDEX IF NOT EXISTS idx_doctors_license_visible ON public.doctors(license_visible);
CREATE INDEX IF NOT EXISTS idx_doctors_pediatric
  ON public.doctors(min_patient_age, max_patient_age) WHERE (is_active = true);
CREATE INDEX IF NOT EXISTS doctors_email_lower_idx
  ON public.doctors(lower(email));
CREATE UNIQUE INDEX IF NOT EXISTS doctors_user_id_idx ON public.doctors(user_id);

-- ═══════════════════════════════════════════════════════════════
-- 3. public.cities
-- Sin FK. Sin migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.cities (
  id        text NOT NULL,
  name      text NOT NULL,
  state     text NOT NULL,
  latitude  double precision NULL,
  longitude double precision NULL,
  CONSTRAINT cities_pkey PRIMARY KEY (id)
);
ALTER TABLE public.cities ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════
-- 4. public.doctor_availability
-- doctor_id sin FK constraint en producción (COMPROBADO: no aparece en
-- information_schema.table_constraints para esta tabla).
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_availability (
  doctor_id  uuid NULL,
  date       date NULL,
  time_slot  time NULL,
  is_booked  boolean NULL DEFAULT false,
  booked_by  uuid NULL,
  expires_at timestamp NULL
);
ALTER TABLE public.doctor_availability ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════
-- 5. public.appointments
-- FK → doctors(id). Sin migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.appointments (
  id             uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id      uuid NULL REFERENCES public.doctors(id),
  patient_name   text NOT NULL,
  patient_email  text NOT NULL,
  patient_phone  text NOT NULL,
  requested_date date NOT NULL,
  requested_time time NOT NULL,
  reason         text NULL,
  status         text NULL DEFAULT 'solicitada'::text,
  created_at     timestamp NULL DEFAULT now(),
  confirmed_at   timestamp NULL,
  CONSTRAINT appointments_pkey PRIMARY KEY (id)
);
ALTER TABLE public.appointments ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════
-- 6. public.admin_actions
-- FK → doctors(id). Sin migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.admin_actions (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  action_type text NOT NULL,
  doctor_id   uuid NULL REFERENCES public.doctors(id),
  doctor_name text NULL,
  admin_email text NULL,
  timestamp   timestamptz NULL DEFAULT now(),
  notes       text NULL,
  CONSTRAINT admin_actions_pkey PRIMARY KEY (id)
);
ALTER TABLE public.admin_actions ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════
-- 7. public.admins
-- FK → auth.users ON DELETE CASCADE.
-- supabase_role añadido por 20261111000001 con IF NOT EXISTS → se incluye.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.admins (
  id           uuid NOT NULL DEFAULT gen_random_uuid(),
  user_id      uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role         text NOT NULL DEFAULT 'admin'::text,
  email        text NULL,
  created_at   timestamptz NULL DEFAULT now(),
  updated_at   timestamptz NULL DEFAULT now(),
  supabase_role text NULL,                           -- 20261111000001 IF NOT EXISTS
  CONSTRAINT admins_pkey PRIMARY KEY (id),
  CONSTRAINT admins_user_id_key UNIQUE (user_id)
);
ALTER TABLE public.admins ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_admins_user_id ON public.admins(user_id);
CREATE INDEX IF NOT EXISTS idx_admins_role    ON public.admins(role);

-- ═══════════════════════════════════════════════════════════════
-- 8. public.subscriptions
-- FK → doctors(id) ON DELETE CASCADE.
-- OMITIDA: columna modules text[] → 20260611000001 la añade.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.subscriptions (
  id               uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id        uuid NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  plan             text NULL DEFAULT 'free'::text
    CHECK (plan IN ('free','premium')),
  status           text NULL DEFAULT 'active'::text
    CHECK (status IN ('active','cancelled','expired')),
  start_date       timestamptz NULL DEFAULT now(),
  end_date         timestamptz NULL,
  payment_method   text NULL,
  payment_proof_url text NULL,
  created_at       timestamptz NULL DEFAULT now(),
  updated_at       timestamptz NULL DEFAULT now(),
  CONSTRAINT subscriptions_pkey PRIMARY KEY (id),
  CONSTRAINT subscriptions_doctor_id_key UNIQUE (doctor_id)
);
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_subscriptions_doctor_id ON public.subscriptions(doctor_id);

-- ═══════════════════════════════════════════════════════════════
-- 9. public.profile_metrics
-- FK → doctors(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.profile_metrics (
  id                 uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id          uuid NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  date               date NULL DEFAULT CURRENT_DATE,
  profile_views      integer NULL DEFAULT 0,
  contact_clicks     integer NULL DEFAULT 0,
  search_appearances integer NULL DEFAULT 0,
  whatsapp_clicks    integer NULL DEFAULT 0,
  phone_clicks       integer NULL DEFAULT 0,
  created_at         timestamptz NULL DEFAULT now(),
  CONSTRAINT profile_metrics_pkey PRIMARY KEY (id),
  CONSTRAINT profile_metrics_doctor_id_date_key UNIQUE (doctor_id, date)
);
ALTER TABLE public.profile_metrics ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_profile_metrics_doctor_id ON public.profile_metrics(doctor_id);
CREATE INDEX IF NOT EXISTS idx_profile_metrics_date      ON public.profile_metrics(date);

-- ═══════════════════════════════════════════════════════════════
-- 10. public.profile_views
-- FK → doctors(id). Sin ON DELETE (NO ACTION).
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.profile_views (
  id         uuid NOT NULL,
  doctor_id  uuid NULL REFERENCES public.doctors(id),
  viewed_at  timestamp NULL DEFAULT now(),
  user_id    uuid NULL,
  source     text NULL,
  CONSTRAINT profile_views_pkey PRIMARY KEY (id)
);
ALTER TABLE public.profile_views ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_profile_views_doctor ON public.profile_views(doctor_id, viewed_at);
CREATE INDEX IF NOT EXISTS idx_profile_views_date   ON public.profile_views(viewed_at);

-- ═══════════════════════════════════════════════════════════════
-- 11. public.doctor_conditions
-- FK → doctors(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_conditions (
  id             uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id      uuid NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  condition_name text NOT NULL,
  category       text NOT NULL
    CHECK (category IN ('principal','otra')),
  created_at     timestamptz NULL DEFAULT now(),
  updated_at     timestamptz NULL DEFAULT now(),
  CONSTRAINT doctor_conditions_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_conditions ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_doctor_conditions_doctor_id ON public.doctor_conditions(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_conditions_category  ON public.doctor_conditions(category);

-- ═══════════════════════════════════════════════════════════════
-- 12. public.doctor_content
-- FK → doctors(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_content (
  id            uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id     uuid NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  title         text NULL,
  content       text NULL,
  type          text NULL
    CHECK (type IN ('photo','video','document')),
  url           text NOT NULL,
  status        text NULL DEFAULT 'pending'::text
    CHECK (status IN ('pending','published','rejected')),
  created_at    timestamptz NULL DEFAULT now(),
  published_at  timestamptz NULL,
  rejected_reason text NULL,
  moderated_by  text NULL,
  moderated_at  timestamptz NULL,
  CONSTRAINT doctor_content_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_content ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_doctor_content_doctor_id ON public.doctor_content(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_content_status    ON public.doctor_content(status);

-- ═══════════════════════════════════════════════════════════════
-- 13. public.doctor_documents
-- FK → doctors(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_documents (
  id                  uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id           uuid NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  document_type       text NULL
    CHECK (document_type IN ('diploma','certification','license','other')),
  document_url        text NOT NULL,
  document_name       text NULL,
  verification_status text NULL DEFAULT 'pending'::text
    CHECK (verification_status IN ('pending','verified','rejected')),
  visible_public      boolean NULL DEFAULT true,
  uploaded_at         timestamptz NULL DEFAULT now(),
  verified_by         text NULL,
  verified_at         timestamptz NULL,
  CONSTRAINT doctor_documents_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_documents ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_doctor_documents_doctor_id ON public.doctor_documents(doctor_id);

-- ═══════════════════════════════════════════════════════════════
-- 14. public.doctor_education
-- FK → doctors(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_education (
  id               uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id        uuid NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  institution      text NOT NULL,
  degree           text NOT NULL,
  field_of_study   text NULL,
  graduation_year  integer NULL,
  created_at       timestamptz NULL DEFAULT now(),
  updated_at       timestamptz NULL DEFAULT now(),
  CONSTRAINT doctor_education_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_education ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_doctor_education_doctor_id ON public.doctor_education(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_education_year      ON public.doctor_education(graduation_year);

-- ═══════════════════════════════════════════════════════════════
-- 15. public.doctor_experience
-- FK → doctors(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_experience (
  id               uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id        uuid NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  institution_name text NOT NULL,
  position         text NULL,
  location         text NULL,
  start_date       date NULL,
  end_date         date NULL,
  is_current       boolean NULL DEFAULT false,
  created_at       timestamptz NULL DEFAULT now(),
  updated_at       timestamptz NULL DEFAULT now(),
  CONSTRAINT doctor_experience_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_experience ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_doctor_experience_doctor_id ON public.doctor_experience(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_experience_current   ON public.doctor_experience(is_current);

-- ═══════════════════════════════════════════════════════════════
-- 16. public.doctor_license_audit_log
-- FK → doctors(id) ON DELETE CASCADE.
-- Nombre original del constraint y del índice pkey: admin_verificaciones_sep_pkey
-- (renombrado lógicamente en producción, conservado tal cual).
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_license_audit_log (
  id                  uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id           uuid NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  professional_license text NOT NULL,
  full_name           text NOT NULL,
  specialty           text NULL,
  estado_solicitud    text NULL DEFAULT 'pendiente_descarga'::text,
  fecha_registro      timestamptz NULL DEFAULT now(),
  fecha_descarga      timestamptz NULL,
  pdf_url             text NULL,
  pdf_filename        text NULL,
  ip_registro         text NULL,
  admin_notas         text NULL,
  datos_sep           jsonb NULL,
  created_at          timestamptz NULL DEFAULT now(),
  CONSTRAINT admin_verificaciones_sep_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_license_audit_log ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_verif_doctor  ON public.doctor_license_audit_log(doctor_id);
CREATE INDEX IF NOT EXISTS idx_verif_cedula  ON public.doctor_license_audit_log(professional_license);
CREATE INDEX IF NOT EXISTS idx_verif_estado  ON public.doctor_license_audit_log(estado_solicitud);

-- ═══════════════════════════════════════════════════════════════
-- 17. public.doctor_licenses
-- FK → doctors(id) ON DELETE CASCADE.
--
-- OMITIDAS (añadidas/creadas por 20261122000001):
--   • specialty_credential_id uuid REFERENCES doctor_specialty_credentials(id)
--     (tabla no existe aún cuando corre la base; 20261122000001 la añade)
--   • UNIQUE (doctor_id, license_number) → doctor_licenses_doctor_id_license_number_key
--     (20261122000001 la añade SIN IF NOT EXISTS → omitir para no causar fallo)
--
-- INCLUIDAS (añadidas con IF NOT EXISTS por 20261122000001):
--   • is_primary boolean NOT NULL DEFAULT false
--   • specialty_text text
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_licenses (
  id              uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id       uuid NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  license_number  text NOT NULL,
  license_type    text NOT NULL
    CHECK (license_type IN ('profesional','especialidad','subespecialidad')),
  institution     text NULL,
  issue_date      date NULL,
  created_at      timestamptz NULL DEFAULT now(),
  updated_at      timestamptz NULL DEFAULT now(),
  is_primary      boolean NOT NULL DEFAULT false,   -- 20261122000001 IF NOT EXISTS
  specialty_text  text NULL,                        -- 20261122000001 IF NOT EXISTS
  CONSTRAINT doctor_licenses_pkey PRIMARY KEY (id)
  -- specialty_credential_id y UNIQUE(doctor_id,license_number) → 20261122000001
);
ALTER TABLE public.doctor_licenses ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_doctor_licenses_doctor_id ON public.doctor_licenses(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_licenses_type      ON public.doctor_licenses(license_type);

-- ═══════════════════════════════════════════════════════════════
-- 18. public.doctor_referrals
-- Sin FK constraint en producción (referrer/referred_doctor_id sin REFERENCES).
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_referrals (
  id                 uuid NOT NULL,
  referrer_doctor_id uuid NULL,
  referred_doctor_id uuid NULL,
  invited_at         timestamp NULL,
  registered_at      timestamp NULL,
  status             text NULL,
  CONSTRAINT doctor_referrals_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_referrals ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_referrals_referrer ON public.doctor_referrals(referrer_doctor_id);
CREATE INDEX IF NOT EXISTS idx_referrals_status   ON public.doctor_referrals(status);

-- ═══════════════════════════════════════════════════════════════
-- 19. public.doctor_search_ranking
-- FK → doctors(id) ON DELETE CASCADE. PK compuesta (doctor_id, specialty, city).
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_search_ranking (
  doctor_id  uuid NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  specialty  text NOT NULL,
  city       text NOT NULL,
  position   integer NOT NULL,
  updated_at date NULL DEFAULT CURRENT_DATE,
  CONSTRAINT doctor_search_ranking_pkey PRIMARY KEY (doctor_id, specialty, city)
);
ALTER TABLE public.doctor_search_ranking ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_ranking_specialty_city
  ON public.doctor_search_ranking(specialty, city, position);

-- ═══════════════════════════════════════════════════════════════
-- 20. public.doctor_social_media
-- FK → doctors(id) ON DELETE CASCADE. UNIQUE (doctor_id, platform).
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_social_media (
  id         uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id  uuid NOT NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  platform   text NOT NULL
    CHECK (platform IN ('facebook','instagram','linkedin','x','youtube','tiktok','twitter')),
  url        text NOT NULL,
  username   text NULL,
  created_at timestamptz NULL DEFAULT now(),
  updated_at timestamptz NULL DEFAULT now(),
  CONSTRAINT doctor_social_media_pkey PRIMARY KEY (id),
  CONSTRAINT doctor_social_media_doctor_id_platform_key UNIQUE (doctor_id, platform)
);
ALTER TABLE public.doctor_social_media ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_doctor_social_media_doctor_id ON public.doctor_social_media(doctor_id);
CREATE INDEX IF NOT EXISTS idx_doctor_social_media_platform  ON public.doctor_social_media(platform);

-- ═══════════════════════════════════════════════════════════════
-- 21. public.doctor_specialties
-- FK → doctors(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.doctor_specialties (
  id            uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id     uuid NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  specialty_name text NOT NULL,
  license_number text NOT NULL,
  council       text NULL,
  is_current    boolean NULL DEFAULT false,
  issue_year    integer NULL,
  created_at    timestamptz NULL DEFAULT now(),
  updated_at    timestamptz NULL DEFAULT now(),
  CONSTRAINT doctor_specialties_pkey PRIMARY KEY (id)
);
ALTER TABLE public.doctor_specialties ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS doctor_specialties_doctor_id_idx ON public.doctor_specialties(doctor_id);

-- ═══════════════════════════════════════════════════════════════
-- 22. public.specialty_councils
-- Sin FK. Sin migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.specialty_councils (
  id                uuid NOT NULL DEFAULT gen_random_uuid(),
  specialty_name    text NOT NULL,
  council_name      text NOT NULL,
  council_short_name text NULL,
  is_active         boolean NULL DEFAULT true,
  created_at        timestamptz NULL DEFAULT now(),
  updated_at        timestamptz NULL DEFAULT now(),
  CONSTRAINT specialty_councils_pkey PRIMARY KEY (id),
  CONSTRAINT specialty_councils_specialty_name_key UNIQUE (specialty_name)
);
ALTER TABLE public.specialty_councils ENABLE ROW LEVEL SECURITY;

-- ═══════════════════════════════════════════════════════════════
-- 23. public.educational_resources
-- Sin FK. Sin migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.educational_resources (
  id              uuid NOT NULL DEFAULT gen_random_uuid(),
  title           text NOT NULL,
  slug            text NOT NULL,
  description     text NULL,
  content         text NULL,
  specialty       text NOT NULL,
  category        text NULL DEFAULT 'articulo'::text,
  image_url       text NULL,
  read_time       integer NULL DEFAULT 5,
  published_at    timestamp NULL DEFAULT now(),
  is_featured     boolean NULL DEFAULT false,
  sponsored_by    text NULL,
  sponsor_logo_url text NULL,
  external_link   text NULL,
  views_count     integer NULL DEFAULT 0,
  is_active       boolean NULL DEFAULT true,
  created_at      timestamp NULL DEFAULT now(),
  updated_at      timestamp NULL DEFAULT now(),
  CONSTRAINT educational_resources_pkey PRIMARY KEY (id),
  CONSTRAINT educational_resources_slug_key UNIQUE (slug)
);
ALTER TABLE public.educational_resources ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_resources_specialty ON public.educational_resources(specialty);
CREATE INDEX IF NOT EXISTS idx_resources_category  ON public.educational_resources(category);
CREATE INDEX IF NOT EXISTS idx_resources_featured
  ON public.educational_resources(is_featured, published_at DESC);
CREATE INDEX IF NOT EXISTS idx_resources_slug      ON public.educational_resources(slug);

-- ═══════════════════════════════════════════════════════════════
-- 24. public.resource_analytics
-- FK → educational_resources(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.resource_analytics (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  resource_id uuid NULL REFERENCES public.educational_resources(id) ON DELETE CASCADE,
  doctor_id   uuid NULL,
  event_type  text NOT NULL,
  metadata    jsonb NULL,
  created_at  timestamp NULL DEFAULT now(),
  CONSTRAINT resource_analytics_pkey PRIMARY KEY (id)
);
ALTER TABLE public.resource_analytics ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_analytics_resource ON public.resource_analytics(resource_id);
CREATE INDEX IF NOT EXISTS idx_analytics_event    ON public.resource_analytics(event_type);

-- ═══════════════════════════════════════════════════════════════
-- 25. public.webinar_registrations
-- FK → educational_resources(id) ON DELETE CASCADE.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.webinar_registrations (
  id          uuid NOT NULL DEFAULT gen_random_uuid(),
  resource_id uuid NULL REFERENCES public.educational_resources(id) ON DELETE CASCADE,
  doctor_id   uuid NULL,
  email       text NULL,
  full_name   text NULL,
  specialty   text NULL,
  registered_at timestamp NULL DEFAULT now(),
  attended    boolean NULL DEFAULT false,
  CONSTRAINT webinar_registrations_pkey PRIMARY KEY (id)
);
ALTER TABLE public.webinar_registrations ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_webinar_resource ON public.webinar_registrations(resource_id);
CREATE INDEX IF NOT EXISTS idx_webinar_doctor   ON public.webinar_registrations(doctor_id);

-- ═══════════════════════════════════════════════════════════════
-- 26. public.citas
-- medico_id sin FK constraint (COMPROBADO: no aparece en table_constraints).
--
-- OMITIDAS (referenciadas por migraciones posteriores):
--   • consultorio_id uuid REFERENCES consultorios(id) ON DELETE SET NULL
--     → 20261005000001 la añade SIN IF NOT EXISTS (tabla consultorios no existe aún)
--   • paciente_id uuid REFERENCES pacientes(id)
--     → 20260723000003 la añade con IF NOT EXISTS (pacientes tampoco existe aún)
--
-- OMITIDOS (índices creados SIN IF NOT EXISTS):
--   • citas_no_doble_reserva   → 20260728000001
--   • idx_citas_consultorio_id → 20261005000001
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.citas (
  id                      uuid NOT NULL DEFAULT gen_random_uuid(),
  medico_id               uuid NOT NULL,
  paciente_nombre         text NOT NULL,
  paciente_email          text NOT NULL,
  paciente_telefono       text NOT NULL,
  fecha                   date NOT NULL,
  hora                    time NOT NULL,
  motivo                  text NULL,
  estado                  text NULL DEFAULT 'pending_verification'::text,
  verification_token      text NULL,
  verification_expires_at timestamptz NULL,
  ip_address              inet NULL,
  risk_score              integer NULL DEFAULT 0,
  created_at              timestamptz NULL DEFAULT now(),
  expires_at              timestamptz NULL,
  review_token            text NULL,
  review_sent_at          timestamptz NULL,
  -- Columnas añadidas con IF NOT EXISTS (seguro incluirlas):
  reminder_sent_at        timestamptz NULL,         -- 20260715031506
  completed_at            timestamptz NULL,          -- 20260723000003
  rejection_reason        text NULL,                 -- 20260806000002
  reminder_2h_sent_at     timestamptz NULL,          -- 20260808000003
  cancelled_at            timestamptz NULL,           -- 20261009000004
  completar_reminder_sent_at timestamptz NULL,        -- 20261019000001
  cancel_token            text NULL,                  -- 20261020000001
  CONSTRAINT citas_pkey PRIMARY KEY (id),
  CONSTRAINT citas_verification_token_key UNIQUE (verification_token)
  -- consultorio_id FK → 20261005000001
  -- paciente_id FK    → 20260723000003
);
ALTER TABLE public.citas ENABLE ROW LEVEL SECURITY;

-- Índices de citas que no están en ninguna migración:
CREATE INDEX IF NOT EXISTS idx_citas_email
  ON public.citas(paciente_email);
CREATE INDEX IF NOT EXISTS idx_citas_email_estado
  ON public.citas(paciente_email, estado);
CREATE INDEX IF NOT EXISTS idx_citas_token
  ON public.citas(verification_token);
-- Índices creados por migraciones con IF NOT EXISTS (seguro incluirlos):
CREATE UNIQUE INDEX IF NOT EXISTS citas_medico_fecha_hora_activa_unique
  ON public.citas(medico_id, fecha, hora)
  WHERE (estado = ANY (ARRAY['pending_verification'::text, 'confirmed'::text]));  -- 20260808000002
CREATE UNIQUE INDEX IF NOT EXISTS citas_cancel_token_idx
  ON public.citas(cancel_token) WHERE (cancel_token IS NOT NULL);                 -- 20261020000001
-- citas_no_doble_reserva   → 20260728000001 (SIN IF NOT EXISTS; se omite aquí)
-- idx_citas_consultorio_id → 20261005000001 (SIN IF NOT EXISTS; se omite aquí)
-- citas_paciente_id_idx    → 20260805000004 (paciente_id no existe aún en base)

-- ═══════════════════════════════════════════════════════════════
-- 27. public.reviews
-- FK → doctors(id) ON DELETE CASCADE.
-- FK → citas(id) [cita_id; sin UNIQUE aquí — 20260727000001 lo añade SIN IF NOT EXISTS].
--
-- INCLUIDAS (para DROP posterior en 20260728000003 con IF EXISTS):
--   • user_id, user_email, email_verified, verification_token, verified_at
--   • UNIQUE (doctor_id, user_id) → reviews_doctor_id_user_id_key
--
-- INCLUIDAS (añadidas con IF NOT EXISTS por 20260807000004):
--   • moderation_status, moderation_reason, moderation_flagged_by,
--     moderation_reviewed_at
--
-- OMITIDA: patient_display_name → añadida por migración 20261023025833.
--
-- OMITIDA: UNIQUE(cita_id) → reviews_cita_id_key [20260727000001 SIN IF NOT EXISTS].
--
-- reviews_rating_check: forma original más permisiva (>= 0) [INFERIDO].
--   20260727000001 la descarta y recrea con >= 1.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.reviews (
  id                     uuid NOT NULL DEFAULT gen_random_uuid(),
  doctor_id              uuid NULL REFERENCES public.doctors(id) ON DELETE CASCADE,
  rating                 numeric NULL,
  comment                text NULL,
  created_at             timestamptz NULL DEFAULT now(),
  is_visible             boolean NULL DEFAULT true,
  cita_id                uuid NULL REFERENCES public.citas(id),
  -- Columnas a eliminar por 20260728000003 (IF EXISTS):
  user_id                uuid NULL,
  user_email             text NULL,
  email_verified         boolean NULL,
  verification_token     text NULL,
  verified_at            timestamptz NULL,
  -- Columnas de moderación (IF NOT EXISTS en 20260807000004):
  moderation_status      text NOT NULL DEFAULT 'pendiente_revision_ia'::text
    CHECK (moderation_status IN ('pendiente_revision_ia','aprobado','señalado')),
  moderation_reason      text NULL,
  moderation_flagged_by  text NULL
    CHECK (moderation_flagged_by IN ('ia','usuario')),
  moderation_reviewed_at timestamptz NULL,
  CONSTRAINT reviews_pkey PRIMARY KEY (id),
  -- Constraint a eliminar por 20260728000003 (IF EXISTS):
  CONSTRAINT reviews_doctor_id_user_id_key UNIQUE (doctor_id, user_id),
  -- rating CHECK original (forma más permisiva) [INFERIDO]:
  CONSTRAINT reviews_rating_check CHECK (rating >= 0 AND rating <= 5)
  -- reviews_cita_id_key UNIQUE(cita_id) → 20260727000001 SIN IF NOT EXISTS
);
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_reviews_doctor_id ON public.reviews(doctor_id);
CREATE INDEX IF NOT EXISTS idx_reviews_visible   ON public.reviews(is_visible);
CREATE INDEX IF NOT EXISTS reviews_moderation_status_idx
  ON public.reviews(moderation_status)
  WHERE (moderation_status = 'señalado'::text);   -- 20260807000004 IF NOT EXISTS

-- ═══════════════════════════════════════════════════════════════
-- 28. public.password_resets
-- Sin FK. Sin migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.password_resets (
  id         uuid NOT NULL DEFAULT gen_random_uuid(),
  email      text NOT NULL,
  token      text NOT NULL,
  expires_at timestamptz NOT NULL,
  used       boolean NULL DEFAULT false,
  created_at timestamptz NULL DEFAULT now(),
  CONSTRAINT password_resets_pkey PRIMARY KEY (id),
  CONSTRAINT password_resets_token_key UNIQUE (token)
);
ALTER TABLE public.password_resets ENABLE ROW LEVEL SECURITY;
CREATE INDEX IF NOT EXISTS idx_password_resets_email ON public.password_resets(email);
CREATE INDEX IF NOT EXISTS idx_password_resets_token ON public.password_resets(token);

-- ═══════════════════════════════════════════════════════════════
-- 29. public.sepomex
-- Sin FK, sin PK, sin constraints. Sin migraciones que la alteren.
-- ═══════════════════════════════════════════════════════════════
CREATE TABLE IF NOT EXISTS public.sepomex (
  cp        text NULL,
  estado    text NULL,
  municipio text NULL,
  ciudad    text NULL,
  colonia   text NULL,
  lat       double precision NULL,
  lng       double precision NULL
);
ALTER TABLE public.sepomex ENABLE ROW LEVEL SECURITY;

-- =============================================================================
-- FIN: 29 tablas creadas.
-- Migraciones que añaden FK DIFERIDAS (tabla destino no existe al correr esta base):
--   • doctor_licenses.specialty_credential_id → doctor_specialty_credentials
--     → creado en 20260722000005, añadida a doctor_licenses en 20261122000001
--   • citas.consultorio_id → consultorios
--     → creado en 20261005000001 (misma migración añade la columna + FK)
--   • citas.paciente_id → pacientes
--     → creado en 20260723000003 (misma migración añade la columna + FK)
-- =============================================================================

-- =============================================================================
-- FUNCIONES SIN ARCHIVO DE MIGRACION
-- Verificadas con pg_get_functiondef() en produccion el 2026-12-09.
-- CREATE OR REPLACE -> idempotentes.
-- NO se modifican search_path ni permisos EXECUTE: lo hacen migraciones posteriores.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.update_updated_at_column()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.sync_verification_status()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
  IF NEW.review_status = 'revisado' THEN
    NEW.verification_status := 'verificado';
  ELSIF NEW.review_status = 'rechazado' THEN
    NEW.verification_status := 'rechazado';
  ELSE
    NEW.verification_status := 'pendiente';
  END IF;
  RETURN NEW;
END;
$function$;

CREATE OR REPLACE FUNCTION public.update_doctor_rating()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
  v_doctor_id uuid := COALESCE(NEW.doctor_id, OLD.doctor_id);
BEGIN
  UPDATE public.doctors
  SET
    rating_avg = COALESCE((
      SELECT AVG(rating) FROM public.reviews
      WHERE doctor_id = v_doctor_id AND is_visible = true
    ), 0),
    rating_count = (
      SELECT COUNT(*) FROM public.reviews
      WHERE doctor_id = v_doctor_id AND is_visible = true
    )
  WHERE id = v_doctor_id;
  RETURN COALESCE(NEW, OLD);
END;
$function$;

-- =============================================================================
-- TRIGGERS SIN ARCHIVO DE MIGRACION
-- Verificados con information_schema.triggers en produccion el 2026-12-09.
-- Los siguientes triggers de las 29 tablas SI tienen archivo y NO van aqui:
--   trg_citas_completed_at / trg_citas_vincular_paciente -> 20260723000003
--   trg_citas_actualizar_chat_sala                      -> 20260724000001
-- =============================================================================

CREATE OR REPLACE TRIGGER trg_sync_verification_status
  BEFORE UPDATE ON public.doctors
  FOR EACH ROW EXECUTE FUNCTION public.sync_verification_status();

CREATE OR REPLACE TRIGGER update_doctor_conditions_updated_at
  BEFORE UPDATE ON public.doctor_conditions
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE TRIGGER update_doctor_education_updated_at
  BEFORE UPDATE ON public.doctor_education
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE TRIGGER update_doctor_experience_updated_at
  BEFORE UPDATE ON public.doctor_experience
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE TRIGGER update_doctor_licenses_updated_at
  BEFORE UPDATE ON public.doctor_licenses
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE TRIGGER update_doctor_social_media_updated_at
  BEFORE UPDATE ON public.doctor_social_media
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE TRIGGER educational_resources_updated_at
  BEFORE UPDATE ON public.educational_resources
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE OR REPLACE TRIGGER trigger_update_rating
  AFTER INSERT OR UPDATE OR DELETE ON public.reviews
  FOR EACH ROW EXECUTE FUNCTION public.update_doctor_rating();

-- =============================================================================
-- POLITICAS RLS SIN ARCHIVO DE MIGRACION
-- Criterio: politica NO aparece en ningun CREATE POLICY de supabase/migrations/.
-- Verificadas con pg_policies en produccion el 2026-12-09.
--
-- NO incluidas (creadas por migraciones posteriores):
--   doctors: admins_select_all_doctors, admins_update_all_doctors,
--            doctors_owner_delete/insert/select/update     -> 20260719000005
--   citas:   allow_select_by_doctor_or_admin,
--            allow_update_by_doctor                        -> 20260727000001
--   reviews: reviews_admin_all, reviews_insert_public      -> 20260727000001/2
--   doctor_license_audit_log: doctor_license_audit_log_admin_only -> 20260719000004
-- =============================================================================

-- doctors
-- Nombre EXACTO de produccion (COMPROBADO con pg_policies 2026-12-09, archivo UTF-8):
CREATE POLICY "Médicos públicos solo datos básicos"
  ON public.doctors FOR SELECT
  USING (is_active = true);

CREATE POLICY "doctors_self"
  ON public.doctors FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- admin_actions
CREATE POLICY "admin_only"
  ON public.admin_actions FOR ALL
  USING (auth.uid() IN (SELECT admins.user_id FROM admins));

CREATE POLICY "admins_full_access"
  ON public.admin_actions FOR ALL
  USING (EXISTS (SELECT 1 FROM admins WHERE admins.user_id = auth.uid()));

-- admins
CREATE POLICY "Admins can view own data"
  ON public.admins FOR SELECT TO authenticated
  USING (auth.uid() = user_id);

-- subscriptions
CREATE POLICY "Admins can manage subscriptions"
  ON public.subscriptions FOR ALL
  USING (true);

CREATE POLICY "Doctors can view own subscription"
  ON public.subscriptions FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

-- profile_metrics
CREATE POLICY "Doctors can view own metrics"
  ON public.profile_metrics FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "System can insert metrics"
  ON public.profile_metrics FOR INSERT
  WITH CHECK (true);

-- doctor_conditions
CREATE POLICY "Cualquiera puede ver condiciones"
  ON public.doctor_conditions FOR SELECT USING (true);

CREATE POLICY "Cualquiera puede ver condiciones tratadas"
  ON public.doctor_conditions FOR SELECT USING (true);

CREATE POLICY "Los médicos pueden actualizar sus condiciones"
  ON public.doctor_conditions FOR UPDATE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden eliminar sus condiciones"
  ON public.doctor_conditions FOR DELETE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden insertar sus condiciones"
  ON public.doctor_conditions FOR INSERT
  WITH CHECK ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden ver sus condiciones tratadas"
  ON public.doctor_conditions FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Solo médico puede gestionar condiciones"
  ON public.doctor_conditions FOR ALL
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Users can manage own conditions"
  ON public.doctor_conditions FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_conditions.doctor_id AND d.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_conditions.doctor_id AND d.user_id = auth.uid()));

-- doctor_content
CREATE POLICY "Admins can moderate content"
  ON public.doctor_content FOR ALL USING (true);

CREATE POLICY "Doctors can insert own content"
  ON public.doctor_content FOR INSERT
  WITH CHECK ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Doctors can view own content"
  ON public.doctor_content FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

-- doctor_documents
CREATE POLICY "Doctors can insert own documents"
  ON public.doctor_documents FOR INSERT
  WITH CHECK ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Doctors can view own documents"
  ON public.doctor_documents FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Public can view verified documents"
  ON public.doctor_documents FOR SELECT
  USING (visible_public = true AND verification_status = 'verified');

-- doctor_education
CREATE POLICY "Cualquiera puede ver educación"
  ON public.doctor_education FOR SELECT USING (true);

CREATE POLICY "Cualquiera puede ver educación de médicos"
  ON public.doctor_education FOR SELECT USING (true);

CREATE POLICY "Los médicos pueden actualizar su educación"
  ON public.doctor_education FOR UPDATE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden eliminar su educación"
  ON public.doctor_education FOR DELETE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden insertar su educación"
  ON public.doctor_education FOR INSERT
  WITH CHECK ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden ver su propia educación"
  ON public.doctor_education FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Solo médico puede gestionar su educación"
  ON public.doctor_education FOR ALL
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Users can manage own education"
  ON public.doctor_education FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_education.doctor_id AND d.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_education.doctor_id AND d.user_id = auth.uid()));

-- doctor_experience
CREATE POLICY "Cualquiera puede ver experiencia"
  ON public.doctor_experience FOR SELECT USING (true);

CREATE POLICY "Cualquiera puede ver experiencia de médicos"
  ON public.doctor_experience FOR SELECT USING (true);

CREATE POLICY "Los médicos pueden actualizar su experiencia"
  ON public.doctor_experience FOR UPDATE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden eliminar su experiencia"
  ON public.doctor_experience FOR DELETE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden insertar su experiencia"
  ON public.doctor_experience FOR INSERT
  WITH CHECK ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden ver su propia experiencia"
  ON public.doctor_experience FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Solo médico puede gestionar su experiencia"
  ON public.doctor_experience FOR ALL
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Users can manage own experience"
  ON public.doctor_experience FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_experience.doctor_id AND d.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_experience.doctor_id AND d.user_id = auth.uid()));

-- doctor_licenses
CREATE POLICY "Cualquiera puede ver cédulas"
  ON public.doctor_licenses FOR SELECT USING (true);

CREATE POLICY "Cualquiera puede ver cédulas de médicos"
  ON public.doctor_licenses FOR SELECT USING (true);

CREATE POLICY "Los médicos pueden actualizar sus cédulas"
  ON public.doctor_licenses FOR UPDATE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden eliminar sus cédulas"
  ON public.doctor_licenses FOR DELETE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden insertar sus cédulas"
  ON public.doctor_licenses FOR INSERT
  WITH CHECK ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden ver sus propias cédulas"
  ON public.doctor_licenses FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Solo médico puede gestionar sus cédulas"
  ON public.doctor_licenses FOR ALL
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Users can manage own licenses"
  ON public.doctor_licenses FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_licenses.doctor_id AND d.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_licenses.doctor_id AND d.user_id = auth.uid()));

-- doctor_social_media
CREATE POLICY "Cualquiera puede ver redes sociales"
  ON public.doctor_social_media FOR SELECT USING (true);

CREATE POLICY "Cualquiera puede ver redes sociales de médicos"
  ON public.doctor_social_media FOR SELECT USING (true);

CREATE POLICY "Los médicos pueden actualizar sus redes"
  ON public.doctor_social_media FOR UPDATE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden eliminar sus redes"
  ON public.doctor_social_media FOR DELETE
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden insertar sus redes"
  ON public.doctor_social_media FOR INSERT
  WITH CHECK ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Los médicos pueden ver sus propias redes"
  ON public.doctor_social_media FOR SELECT
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Solo médico puede gestionar sus redes"
  ON public.doctor_social_media FOR ALL
  USING ((auth.uid())::text = (doctor_id)::text);

CREATE POLICY "Users can manage own social media"
  ON public.doctor_social_media FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_social_media.doctor_id AND d.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_social_media.doctor_id AND d.user_id = auth.uid()));

-- doctor_specialties
CREATE POLICY "Doctors can delete own specialties"
  ON public.doctor_specialties FOR DELETE TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_specialties.doctor_id AND d.user_id = auth.uid()));

CREATE POLICY "Doctors can insert own specialties"
  ON public.doctor_specialties FOR INSERT TO authenticated
  WITH CHECK (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_specialties.doctor_id AND d.user_id = auth.uid()));

CREATE POLICY "Doctors can update own specialties"
  ON public.doctor_specialties FOR UPDATE TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_specialties.doctor_id AND d.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_specialties.doctor_id AND d.user_id = auth.uid()));

CREATE POLICY "Doctors can view own specialties"
  ON public.doctor_specialties FOR SELECT TO authenticated
  USING (EXISTS (SELECT 1 FROM doctors d WHERE d.id = doctor_specialties.doctor_id AND d.user_id = auth.uid()));

-- specialty_councils
CREATE POLICY "Public can view specialty councils"
  ON public.specialty_councils FOR SELECT USING (true);

CREATE POLICY "Only admins can modify specialty councils"
  ON public.specialty_councils FOR ALL TO authenticated
  USING (EXISTS (SELECT 1 FROM admins WHERE admins.user_id = auth.uid() AND admins.role = ANY (ARRAY['superadmin','admin'])))
  WITH CHECK (EXISTS (SELECT 1 FROM admins WHERE admins.user_id = auth.uid() AND admins.role = ANY (ARRAY['superadmin','admin'])));

-- educational_resources
CREATE POLICY "Admin puede gestionar recursos"
  ON public.educational_resources FOR ALL USING (true);

CREATE POLICY "Recursos activos son públicos"
  ON public.educational_resources FOR SELECT USING (is_active = true);

-- resource_analytics
CREATE POLICY "Cualquiera puede registrar analytics"
  ON public.resource_analytics FOR INSERT WITH CHECK (true);

-- webinar_registrations
CREATE POLICY "Cualquiera puede registrarse a webinars"
  ON public.webinar_registrations FOR INSERT WITH CHECK (true);

-- reviews (reviews_admin_all / reviews_insert_public -> migraciones 20260727000001/2)
CREATE POLICY "reviews_select_public"
  ON public.reviews FOR SELECT USING (is_visible = true);

CREATE POLICY "reviews_select_doctor"
  ON public.reviews FOR SELECT
  USING (doctor_id IN (SELECT doctors.id FROM doctors WHERE doctors.user_id = auth.uid()));

CREATE POLICY "reviews_service_role"
  ON public.reviews FOR ALL
  USING ((auth.jwt() ->> 'role') = 'service_role')
  WITH CHECK ((auth.jwt() ->> 'role') = 'service_role');

-- users
CREATE POLICY "Public can view users"
  ON public.users FOR SELECT USING (true);

CREATE POLICY "Anyone can insert users"
  ON public.users FOR INSERT WITH CHECK (true);

-- password_resets
CREATE POLICY "block_all"
  ON public.password_resets FOR ALL USING (false);

CREATE POLICY "service_role_only_password_resets"
  ON public.password_resets FOR ALL
  USING ((auth.jwt() ->> 'role') = 'service_role');

-- =============================================================================
-- GRANTS DE TABLA
-- Verificados con information_schema.role_table_grants en produccion 2026-12-09.
-- NOTA: public.doctors solo tiene service_role (anon/authenticated sin grant
-- de tabla; su acceso lo controlan las politicas de migraciones posteriores).
-- =============================================================================

GRANT ALL ON TABLE public.doctors TO service_role;

GRANT ALL ON TABLE public.users                    TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.cities                   TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_availability      TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.appointments             TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.admin_actions            TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.admins                   TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.subscriptions            TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.profile_metrics          TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.profile_views            TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_conditions        TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_content           TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_documents         TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_education         TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_experience        TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_license_audit_log TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_licenses          TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_referrals         TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_search_ranking    TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_social_media      TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.doctor_specialties       TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.specialty_councils       TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.educational_resources    TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.resource_analytics       TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.webinar_registrations    TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.citas                    TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.reviews                  TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.password_resets          TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.sepomex                  TO anon, authenticated, service_role;

-- =============================================================================
-- FIN DE MIGRACION BASE
-- =============================================================================
