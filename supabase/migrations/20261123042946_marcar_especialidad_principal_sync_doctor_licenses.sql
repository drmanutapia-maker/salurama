
CREATE OR REPLACE FUNCTION public.marcar_especialidad_principal(p_doctor_id uuid, p_specialty_row_id uuid)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
  v_old_specialty_name   text;
  v_old_mapping_id       uuid;
  v_old_council          text;
  v_new_specialty_name   text;
  v_new_mapping_id       uuid;
  v_professional_license text;
BEGIN
  -- 1. La fila de la especialidad ENTRANTE debe pertenecer a este médico.
  SELECT specialty_name INTO v_new_specialty_name
  FROM public.doctor_specialties
  WHERE id = p_specialty_row_id AND doctor_id = p_doctor_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'La especialidad no pertenece a este médico o no existe';
  END IF;

  -- 2. Especialidad principal ANTES del cambio + cédula general.
  SELECT specialty, professional_license
    INTO v_old_specialty_name, v_professional_license
  FROM public.doctors
  WHERE id = p_doctor_id;

  IF v_old_specialty_name = v_new_specialty_name THEN
    RAISE EXCEPTION 'Esa ya es la especialidad principal';
  END IF;

  IF v_professional_license IS NULL THEN
    RAISE EXCEPTION 'El médico no tiene cédula general registrada — no se puede completar el intercambio';
  END IF;

  -- 3. Consejo CONACEM de la especialidad SALIENTE.
  SELECT cc.council_name INTO v_old_council
  FROM public.specialty_granular_mapping m
  LEFT JOIN public.conacem_councils cc ON cc.id = m.conacem_council_id
  WHERE m.granular_name = v_old_specialty_name;

  -- 4. Mapeo de la especialidad ENTRANTE.
  SELECT id INTO v_new_mapping_id
  FROM public.specialty_granular_mapping
  WHERE granular_name = v_new_specialty_name;

  -- 5. Cambia la especialidad principal visible en el perfil/buscador/SEO.
  UPDATE public.doctors SET specialty = v_new_specialty_name WHERE id = p_doctor_id;

  -- 6. La que ERA principal deja de ser is_primary en doctor_specialty_credentials.
  UPDATE public.doctor_specialty_credentials
  SET is_primary = false
  WHERE doctor_id = p_doctor_id AND is_primary = true;

  -- 7. La ENTRANTE se marca is_primary en doctor_specialty_credentials.
  UPDATE public.doctor_specialty_credentials
  SET is_primary = true
  WHERE doctor_id = p_doctor_id AND specialty_mapping_id = v_new_mapping_id;

  -- 7b. Sincronizar doctor_licenses.is_primary con doctor_specialty_credentials.
  UPDATE public.doctor_licenses
  SET is_primary = false
  WHERE doctor_id = p_doctor_id
    AND specialty_credential_id IN (
      SELECT id FROM public.doctor_specialty_credentials
      WHERE doctor_id = p_doctor_id AND is_primary = false
    );

  UPDATE public.doctor_licenses
  SET is_primary = true
  WHERE doctor_id = p_doctor_id
    AND specialty_credential_id IN (
      SELECT id FROM public.doctor_specialty_credentials
      WHERE doctor_id = p_doctor_id AND is_primary = true
    );

  -- 8. La SALIENTE se registra como especialidad adicional.
  IF NOT EXISTS (
    SELECT 1 FROM public.doctor_specialties
    WHERE doctor_id = p_doctor_id AND specialty_name = v_old_specialty_name
  ) THEN
    INSERT INTO public.doctor_specialties (doctor_id, specialty_name, license_number, council, is_current)
    VALUES (p_doctor_id, v_old_specialty_name, v_professional_license, v_old_council, true);
  END IF;

  -- 9. La ENTRANTE deja de estar en la lista de adicionales.
  DELETE FROM public.doctor_specialties WHERE id = p_specialty_row_id;
END;
$function$;
