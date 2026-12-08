-- Paso 3: funciones para rotación y verificación de CRON_SECRET
-- Solo ejecutables por service_role.

-- ============================================================
-- rotar_secreto_cron()
-- Genera un nuevo UUID, actualiza vault.secrets 'cron_secret',
-- y retorna el nuevo valor para que el admin lo copie al panel
-- de Edge Functions como variable CRON_SECRET.
-- ============================================================
CREATE OR REPLACE FUNCTION public.rotar_secreto_cron()
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, vault
AS $$
DECLARE
  v_nuevo_valor text;
  v_secret_id   uuid := 'c7b8fc51-02ff-4c1a-accc-f94907b2a776';
BEGIN
  v_nuevo_valor := gen_random_uuid()::text;
  PERFORM vault.update_secret(v_secret_id, v_nuevo_valor);
  RETURN v_nuevo_valor;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.rotar_secreto_cron() FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.rotar_secreto_cron() TO service_role;

COMMENT ON FUNCTION public.rotar_secreto_cron() IS
  'Genera nuevo CRON_SECRET en Vault. Retorna el valor para copiarlo manualmente en el panel de Edge Functions como variable CRON_SECRET en: citas-reminder, citas-reminder-2h, citas-completar-recordatorio, moderacion-pendiente, review-response-notify.';

-- ============================================================
-- verificar_secreto_cron(valor_ef text)
-- Compara el valor configurado en las EFs contra el de Vault.
-- Retorna TRUE si coinciden.
-- ============================================================
CREATE OR REPLACE FUNCTION public.verificar_secreto_cron(valor_ef text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, vault
AS $$
DECLARE
  v_vault_valor text;
  v_secret_id   uuid := 'c7b8fc51-02ff-4c1a-accc-f94907b2a776';
BEGIN
  SELECT decrypted_secret
    INTO v_vault_valor
    FROM vault.decrypted_secrets
   WHERE id = v_secret_id;

  IF v_vault_valor IS NULL THEN
    RAISE EXCEPTION 'cron_secret no encontrado en Vault (id: %)', v_secret_id;
  END IF;

  RETURN v_vault_valor = valor_ef;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.verificar_secreto_cron(text) FROM PUBLIC, anon, authenticated;
GRANT  EXECUTE ON FUNCTION public.verificar_secreto_cron(text) TO service_role;

COMMENT ON FUNCTION public.verificar_secreto_cron(text) IS
  'Verifica que el valor configurado en las EFs (CRON_SECRET) coincida con el de Vault. Retorna TRUE si coinciden.';
