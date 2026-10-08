-- Apply after supabase_schema.sql, before distributing the updated application.
-- Idempotent, no user or report data is deleted. Existing admins must receive
-- app_metadata.role='admin' through a trusted Auth administration operation.
BEGIN;

ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.interventions ENABLE ROW LEVEL SECURITY;

-- Replace policies on these application tables so no permissive demo policy remains.
DO $$ DECLARE p record; BEGIN
  FOR p IN SELECT schemaname, tablename, policyname FROM pg_policies
    WHERE schemaname = 'public' AND tablename IN ('users','reports','interventions')
  LOOP EXECUTE format('DROP POLICY %I ON %I.%I', p.policyname, p.schemaname, p.tablename); END LOOP;
END $$;

REVOKE ALL ON public.users, public.reports, public.interventions FROM anon, authenticated;
GRANT SELECT, INSERT ON public.users TO authenticated;
GRANT SELECT, INSERT, UPDATE ON public.reports TO authenticated;
GRANT SELECT, INSERT ON public.interventions TO authenticated;

CREATE POLICY users_read ON public.users FOR SELECT TO authenticated
  USING (id = (SELECT auth.uid()) OR (SELECT auth.jwt()->'app_metadata'->>'role') = 'admin');
CREATE POLICY users_insert ON public.users FOR INSERT TO authenticated
  WITH CHECK (id = (SELECT auth.uid()) AND email = (SELECT auth.jwt()->>'email') AND
    role = CASE WHEN (SELECT auth.jwt()->'app_metadata'->>'role') = 'admin' THEN 'admin' ELSE 'citizen' END);

-- The shared map is visible to signed-in citizens and admins.
CREATE POLICY reports_read ON public.reports FOR SELECT TO authenticated USING (true);
CREATE POLICY reports_insert ON public.reports FOR INSERT TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid())::text AND status = 'pending');
CREATE POLICY reports_admin_update ON public.reports FOR UPDATE TO authenticated
  USING ((SELECT auth.jwt()->'app_metadata'->>'role') = 'admin')
  WITH CHECK ((SELECT auth.jwt()->'app_metadata'->>'role') = 'admin');
-- Admin status updates cannot rewrite ownership, location or other report details.
REVOKE UPDATE ON public.reports FROM authenticated;
GRANT UPDATE (status, updated_at) ON public.reports TO authenticated;

CREATE POLICY interventions_read ON public.interventions FOR SELECT TO authenticated
  USING ((SELECT auth.jwt()->'app_metadata'->>'role') = 'admin' OR EXISTS (
    SELECT 1 FROM public.reports r WHERE r.id = report_id AND r.user_id = (SELECT auth.uid())::text));
CREATE POLICY interventions_admin_insert ON public.interventions FOR INSERT TO authenticated
  WITH CHECK ((SELECT auth.jwt()->'app_metadata'->>'role') = 'admin' AND admin_id = (SELECT auth.uid())::text);

DROP POLICY IF EXISTS "Public access to caniv-photos" ON storage.objects;
DROP POLICY IF EXISTS "Public upload to caniv-photos" ON storage.objects;
DROP POLICY IF EXISTS caniv_photos_read ON storage.objects;
DROP POLICY IF EXISTS caniv_photos_insert ON storage.objects;
DROP POLICY IF EXISTS caniv_photos_update ON storage.objects;
CREATE POLICY caniv_photos_read ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'caniv-photos');
CREATE POLICY caniv_photos_insert ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'caniv-photos' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);
CREATE POLICY caniv_photos_update ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'caniv-photos' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text)
  WITH CHECK (bucket_id = 'caniv-photos' AND (storage.foldername(name))[1] = (SELECT auth.uid())::text);

-- Quota for the authenticated assistant: ten requests per user per hour.
CREATE SCHEMA IF NOT EXISTS private;
CREATE TABLE IF NOT EXISTS private.assistant_quota (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  window_start timestamptz NOT NULL, request_count integer NOT NULL
);
ALTER TABLE private.assistant_quota ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.assistant_quota FROM anon, authenticated;
CREATE OR REPLACE FUNCTION private.consume_assistant_quota() RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE n integer; uid uuid := auth.uid(); BEGIN
  IF uid IS NULL THEN RETURN false; END IF;
  INSERT INTO private.assistant_quota AS q (user_id, window_start, request_count)
  VALUES (uid, now(), 1)
  ON CONFLICT (user_id) DO UPDATE SET
    window_start = CASE WHEN q.window_start < now() - interval '1 hour' THEN now() ELSE q.window_start END,
    request_count = CASE WHEN q.window_start < now() - interval '1 hour' THEN 1 ELSE q.request_count + 1 END
  RETURNING request_count INTO n;
  RETURN n <= 10;
END $$;
REVOKE ALL ON FUNCTION private.consume_assistant_quota() FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated;
GRANT EXECUTE ON FUNCTION private.consume_assistant_quota() TO authenticated;
CREATE OR REPLACE FUNCTION public.consume_assistant_quota() RETURNS boolean
LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$ SELECT private.consume_assistant_quota(); $$;
REVOKE ALL ON FUNCTION public.consume_assistant_quota() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.consume_assistant_quota() TO authenticated;
COMMIT;
