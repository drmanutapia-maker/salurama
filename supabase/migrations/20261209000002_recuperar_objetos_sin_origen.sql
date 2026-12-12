-- Recuperado de producción el 2026-12-09.
-- Estos objetos existían en producción sin correspondencia en ninguna migración del repo
-- (creados fuera de git directamente sobre la base de datos).
--
-- clean_expired_appointments: usa la tabla appointment_requests, que no existe en producción.
--   Candidata a borrarse en la etapa D (limpieza) tras confirmar que nada la llama.
-- get_doctor_rating: viva; la llama app/dashboard/page.tsx:201. No borrar.
-- increment_profile_metric: inserta o actualiza profile_metrics.
-- trg_sync_verification_status: trigger sobre public.doctors con cláusula WHEN que restringe
--   la ejecución solo cuando cambia review_status. El repo lo tenía sin WHEN.
--
-- No incluye: rls_auto_enable ni el event trigger ensure_rls (automatización de la plataforma Supabase).

CREATE OR REPLACE FUNCTION public.clean_expired_appointments()
 RETURNS void
 LANGUAGE plpgsql
AS $function$
BEGIN
  UPDATE appointment_requests
  SET status = 'expirada'
  WHERE status = 'solicitada'
  AND expires_at < NOW();
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_doctor_rating(doctor_uuid uuid)
 RETURNS TABLE(promedio numeric, total bigint)
 LANGUAGE plpgsql
AS $function$
BEGIN
  RETURN QUERY
  SELECT
    COALESCE(AVG(rating), 0)::NUMERIC,
    COUNT(*)::BIGINT
  FROM reviews
  WHERE doctor_id = doctor_uuid AND is_visible = true;
END;
$function$;

CREATE OR REPLACE FUNCTION public.increment_profile_metric(p_doctor_id uuid, p_metric text)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
BEGIN
  INSERT INTO profile_metrics (doctor_id, date, profile_views, contact_clicks, search_appearances, whatsapp_clicks, phone_clicks)
  VALUES (p_doctor_id, CURRENT_DATE, 
    CASE WHEN p_metric = 'profile_views' THEN 1 ELSE 0 END,
    CASE WHEN p_metric = 'contact_clicks' THEN 1 ELSE 0 END,
    CASE WHEN p_metric = 'search_appearances' THEN 1 ELSE 0 END,
    CASE WHEN p_metric = 'whatsapp_clicks' THEN 1 ELSE 0 END,
    CASE WHEN p_metric = 'phone_clicks' THEN 1 ELSE 0 END
  )
  ON CONFLICT (doctor_id, date) DO UPDATE SET
    profile_views = profile_views + CASE WHEN p_metric = 'profile_views' THEN 1 ELSE 0 END,
    contact_clicks = contact_clicks + CASE WHEN p_metric = 'contact_clicks' THEN 1 ELSE 0 END,
    search_appearances = search_appearances + CASE WHEN p_metric = 'search_appearances' THEN 1 ELSE 0 END,
    whatsapp_clicks = whatsapp_clicks + CASE WHEN p_metric = 'whatsapp_clicks' THEN 1 ELSE 0 END,
    phone_clicks = phone_clicks + CASE WHEN p_metric = 'phone_clicks' THEN 1 ELSE 0 END;
END;
$function$;

DROP TRIGGER IF EXISTS trg_sync_verification_status ON public.doctors;
CREATE TRIGGER trg_sync_verification_status
  BEFORE UPDATE ON public.doctors
  FOR EACH ROW
  WHEN ((old.review_status IS DISTINCT FROM new.review_status))
  EXECUTE FUNCTION sync_verification_status();
