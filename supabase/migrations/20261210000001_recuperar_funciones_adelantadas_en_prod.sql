-- Recuperado de producción el 2026-12-10. Copia fiel: no corrige nada.
-- Producción iba adelante del repo en estas 5 funciones, sin migración ni registro encontrado.
-- Pendiente etapa B: hema.audit_trigger_function no guarda user_id, ip_address ni user_agent.
-- Pendiente etapa D: nearby_doctors usa consultorios.es_principal, columna que no existe.

-- hema_list_recent_lab_panels cambia su tipo de retorno: hay que borrarla antes de crearla.
DROP FUNCTION IF EXISTS public.hema_list_recent_lab_panels(integer);
CREATE OR REPLACE FUNCTION hema.audit_trigger_function()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_entity_id uuid;
  v_tenant_id uuid;
  v_before_json jsonb;
  v_after_json jsonb;
  v_prev_hash text;
  v_row_hash text;
  v_row jsonb;
BEGIN
  IF TG_OP = 'DELETE' THEN
    v_entity_id := OLD.id;
    v_before_json := to_jsonb(OLD);
    v_after_json := NULL;
    v_row := v_before_json;
  ELSIF TG_OP = 'INSERT' THEN
    v_entity_id := NEW.id;
    v_before_json := NULL;
    v_after_json := to_jsonb(NEW);
    v_row := v_after_json;
  ELSE
    v_entity_id := NEW.id;
    v_before_json := to_jsonb(OLD);
    v_after_json := to_jsonb(NEW);
    v_row := v_after_json;
  END IF;
  v_tenant_id := COALESCE(
    (v_row->>'tenant_id')::uuid,
    hema.current_tenant_id()
  );
  SELECT row_hash INTO v_prev_hash
  FROM hema.audit_log
  WHERE entity = TG_TABLE_NAME AND entity_id = v_entity_id
  ORDER BY id DESC LIMIT 1;
  v_row_hash := encode(
    extensions.digest(
      COALESCE(v_prev_hash, '') || TG_OP || TG_TABLE_NAME || COALESCE(v_entity_id::text, '') || COALESCE(v_after_json::text, v_before_json::text, ''),
      'sha256'
    ),
    'hex'
  );
  INSERT INTO hema.audit_log (tenant_id, entity, entity_id, action, before_json, after_json, prev_row_hash, row_hash)
  VALUES (v_tenant_id, TG_TABLE_NAME, v_entity_id, TG_OP, v_before_json, v_after_json, v_prev_hash, v_row_hash);
  IF TG_OP = 'DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.hema_list_recent_lab_panels(p_limit integer DEFAULT 30)
 RETURNS TABLE(id uuid, patient_id uuid, patient_name text, collected_at timestamp with time zone, source text, reviewed_by uuid, value_count integer, lab_values jsonb)
 LANGUAGE sql
 STABLE
AS $function$
  SELECT
    p.id,
    p.patient_id,
    convert_from(pt.full_name_encrypted, 'UTF8') AS patient_name,
    p.collected_at,
    p.source,
    p.reviewed_by,
    (SELECT count(*)::int FROM hema.lab_values v WHERE v.panel_id = p.id) AS value_count,
    COALESCE((
      SELECT jsonb_agg(jsonb_build_object(
        'analyte', v.analyte, 'value', v.value, 'unit', v.unit,
        'reference_low', v.reference_low, 'reference_high', v.reference_high, 'flag', v.flag
      ))
      FROM hema.lab_values v WHERE v.panel_id = p.id
    ), '[]'::jsonb) AS lab_values
  FROM hema.lab_panels p
  JOIN hema.patients pt ON pt.id = p.patient_id
  ORDER BY p.collected_at DESC
  LIMIT p_limit;
$function$
;
CREATE OR REPLACE FUNCTION public.hema_next_expediente_sequential(p_tenant_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_next int;
BEGIN
  INSERT INTO hema.tenant_patient_counters (tenant_id, last_sequential)
  VALUES (p_tenant_id, 1)
  ON CONFLICT (tenant_id) DO UPDATE
    SET last_sequential = hema.tenant_patient_counters.last_sequential + 1
  RETURNING last_sequential INTO v_next;

  RETURN v_next;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.nearby_doctors(user_lat double precision, user_lng double precision, radius_km integer DEFAULT 50, specialty_filter text DEFAULT NULL::text)
 RETURNS TABLE(id uuid, slug text, full_name text, specialty text, photo_url text, ciudad text, estado text, consultation_price_general numeric, years_experience integer, min_patient_age integer, max_patient_age integer, atiende_ninos boolean, clinic_lat numeric, clinic_lng numeric, hospital_affiliation text, languages text[], insurance_accepted text, professional_license text, professional_title text, rating_avg numeric, rating_count integer, created_at timestamp with time zone, distance_meters double precision)
 LANGUAGE plpgsql
 STABLE
AS $function$
BEGIN
  RETURN QUERY
  SELECT
    d.id,
    d.slug,
    d.full_name,
    d.specialty,
    d.photo_url,
    cp.ciudad,
    cp.estado,
    d.consultation_price_general,
    d.years_experience,
    d.min_patient_age,
    d.max_patient_age,
    d.atiende_ninos,
    cp.lat AS clinic_lat,
    cp.lng AS clinic_lng,
    d.hospital_affiliation,
    d.languages,
    d.insurance_accepted,
    d.professional_license,
    d.professional_title,
    d.rating_avg,
    d.rating_count,
    d.created_at,
    ubic.distancia_min AS distance_meters
  FROM public.doctors d
  -- Consultorio principal para ciudad, estado y coordenadas de display
  JOIN public.consultorios cp
    ON cp.doctor_id = d.id
    AND cp.es_principal = true
    AND cp.activo = true
    AND cp.orden = 1
  -- Distancia mínima entre el paciente y CUALQUIER consultorio activo del médico
  CROSS JOIN LATERAL (
    SELECT MIN(
      st_distance(
        st_point(c.lng::float, c.lat::float)::geography,
        st_point(user_lng, user_lat)::geography
      )
    ) AS distancia_min
    FROM public.consultorios c
    WHERE c.doctor_id = d.id
      AND c.activo = true
      AND c.lat IS NOT NULL
      AND c.lng IS NOT NULL
  ) AS ubic
  WHERE d.is_active = true
    AND ubic.distancia_min IS NOT NULL
    AND ubic.distancia_min <= radius_km * 1000
    AND (specialty_filter IS NULL OR d.specialty ILIKE '%' || specialty_filter || '%')
  ORDER BY ubic.distancia_min ASC
  LIMIT 50;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.review_responses_audit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.respuesta IS NOT DISTINCT FROM NEW.respuesta THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.review_responses_audit_log (review_id, doctor_id, accion, contenido_anterior, actor_user_id)
  VALUES (
    OLD.review_id,
    OLD.doctor_id,
    CASE TG_OP WHEN 'UPDATE' THEN 'editado' ELSE 'eliminado' END,
    OLD.respuesta,
    auth.uid()
  );

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$function$
;
