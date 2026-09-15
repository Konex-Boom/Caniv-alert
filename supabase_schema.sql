-- =================================================================
-- SCRIPT DE CRÉATION DE LA BASE DE DONNÉES SUPABASE : CANIV'ALERT
-- À exécuter dans l'éditeur SQL de votre tableau de bord Supabase
-- =================================================================

-- 1. Table Utilisateurs (Profils)
CREATE TABLE IF NOT EXISTS public.users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('citizen', 'admin')) DEFAULT 'citizen',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. Table Signalements
CREATE TABLE IF NOT EXISTS public.reports (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    photo TEXT,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    obstruction_level TEXT NOT NULL CHECK (obstruction_level IN ('low', 'medium', 'high')),
    observation TEXT,
    status TEXT NOT NULL CHECK (status IN ('pending', 'verified', 'processing', 'resolved', 'rejected')) DEFAULT 'pending',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 3. Table Interventions Administrateur
CREATE TABLE IF NOT EXISTS public.interventions (
    id TEXT PRIMARY KEY,
    report_id TEXT NOT NULL REFERENCES public.reports(id) ON DELETE CASCADE,
    admin_id TEXT NOT NULL,
    comment TEXT NOT NULL,
    intervention_date TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Index pour accélérer les requêtes
CREATE INDEX IF NOT EXISTS idx_reports_user_id ON public.reports(user_id);
CREATE INDEX IF NOT EXISTS idx_reports_status ON public.reports(status);
CREATE INDEX IF NOT EXISTS idx_interventions_report_id ON public.interventions(report_id);

-- Activer Row Level Security (RLS)
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.interventions ENABLE ROW LEVEL SECURITY;

-- Politiques de sécurité (autorise la lecture et écriture pour la démonstration L3)
CREATE POLICY "Public read reports" ON public.reports FOR SELECT USING (true);
CREATE POLICY "Public insert reports" ON public.reports FOR INSERT WITH CHECK (true);
CREATE POLICY "Public update reports" ON public.reports FOR UPDATE USING (true);

CREATE POLICY "Public read interventions" ON public.interventions FOR SELECT USING (true);
CREATE POLICY "Public insert interventions" ON public.interventions FOR INSERT WITH CHECK (true);

CREATE POLICY "Public read users" ON public.users FOR SELECT USING (true);
CREATE POLICY "Public insert users" ON public.users FOR INSERT WITH CHECK (true);

-- Création du bucket de stockage pour les photos
INSERT INTO storage.buckets (id, name, public) 
VALUES ('caniv-photos', 'caniv-photos', true)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Public access to caniv-photos" 
ON storage.objects FOR SELECT USING (bucket_id = 'caniv-photos');

CREATE POLICY "Public upload to caniv-photos" 
ON storage.objects FOR INSERT WITH CHECK (bucket_id = 'caniv-photos');

-- =================================================================
-- 6. REALTIME : activer la diffusion en direct des INSERT/UPDATE
--    (nécessaire pour que les nouveaux signalements apparaissent
--    instantanément côté Admin, sans sync manuelle)
-- =================================================================
ALTER PUBLICATION supabase_realtime ADD TABLE public.reports;
ALTER PUBLICATION supabase_realtime ADD TABLE public.interventions;
