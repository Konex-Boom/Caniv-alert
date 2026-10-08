-- Run against an isolated Supabase test database, after applying both SQL files.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SET search_path = public, extensions;
SELECT plan(10);
INSERT INTO auth.users (id, email) VALUES
  ('11111111-1111-4111-8111-111111111111', 'citizen@test.invalid'),
  ('22222222-2222-4222-8222-222222222222', 'admin@test.invalid');

SET LOCAL ROLE anon;
SELECT throws_ok('SELECT * FROM public.users', '42501', NULL, 'signed-out users cannot read profiles');
RESET ROLE;
SELECT set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated","app_metadata":{},"user_metadata":{"role":"admin"}}', true);
SET LOCAL ROLE authenticated;
SELECT lives_ok($$INSERT INTO public.reports (id,user_id,latitude,longitude,obstruction_level) VALUES
  ('security-report','11111111-1111-4111-8111-111111111111',-23,43,'high')$$, 'citizen can create own pending report');
SELECT throws_ok($$INSERT INTO public.reports (id,user_id,latitude,longitude,obstruction_level) VALUES
  ('spoofed-report','22222222-2222-4222-8222-222222222222',-23,43,'high')$$, '42501', NULL, 'citizen cannot impersonate another owner');
SELECT throws_ok($$INSERT INTO public.users (id,name,email,role) VALUES
  ('11111111-1111-4111-8111-111111111111','Citizen','citizen@test.invalid','admin')$$,
  '42501', NULL, 'user_metadata cannot grant admin privileges');
UPDATE public.reports SET status='resolved' WHERE id='security-report';
SELECT is((SELECT status FROM public.reports WHERE id='security-report'), 'pending', 'citizen cannot resolve reports');
SELECT throws_ok($$INSERT INTO public.interventions (id,report_id,admin_id,comment,intervention_date) VALUES
  ('invalid-intervention','security-report','11111111-1111-4111-8111-111111111111','Test',now())$$,
  '42501', NULL, 'citizen cannot create admin interventions');
RESET ROLE;
SELECT set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated","app_metadata":{"role":"admin"}}', true);
SET LOCAL ROLE authenticated;
UPDATE public.reports SET status='resolved' WHERE id='security-report';
SELECT is((SELECT status FROM public.reports WHERE id='security-report'), 'resolved', 'trusted admin can resolve reports');
SELECT throws_ok($$UPDATE public.reports SET user_id='other' WHERE id='security-report'$$,
  '42501', NULL, 'admin status permission cannot rewrite ownership');
SELECT lives_ok($$INSERT INTO public.interventions (id,report_id,admin_id,comment,intervention_date) VALUES
  ('valid-intervention','security-report','22222222-2222-4222-8222-222222222222','Test',now())$$,
  'trusted admin can create interventions');
SELECT is((SELECT count(*)::integer FROM generate_series(1,11) WHERE public.consume_assistant_quota()),
  10, 'assistant limits each authenticated user to ten requests per hour');
RESET ROLE;
SELECT * FROM finish();
ROLLBACK;
