CREATE POLICY "doctor_licenses_admin_all"
  ON doctor_licenses
  FOR ALL
  TO public
  USING (EXISTS (SELECT 1 FROM admins WHERE admins.user_id = auth.uid()))
  WITH CHECK (EXISTS (SELECT 1 FROM admins WHERE admins.user_id = auth.uid()));
