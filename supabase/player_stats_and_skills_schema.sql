-- ============================================================================
-- Captain: Player Manual Statistics, Dual-Team Skill Clicks, Skills Board,
-- Match Results & Weekly Export Logs Schema (Idempotent Migration + RLS)
-- ============================================================================

-- 1. Player Manual Statistics & Dual-Team Playground State
CREATE TABLE IF NOT EXISTS public.player_manual_stats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    player_id TEXT NOT NULL,
    player_name TEXT NOT NULL,
    jersey_number INT DEFAULT 0,
    position TEXT DEFAULT '',
    team_side TEXT DEFAULT 'home' CHECK (team_side IN ('home', 'away')),
    is_home_team BOOLEAN DEFAULT TRUE,
    pitch_x NUMERIC(4,3) DEFAULT 0.5,
    pitch_y NUMERIC(4,3) DEFAULT 0.5,
    matches INT DEFAULT 0,
    minutes INT DEFAULT 0,
    goals INT DEFAULT 0,
    assists INT DEFAULT 0,
    shots INT DEFAULT 0,
    shots_on_target INT DEFAULT 0,
    passes INT DEFAULT 0,
    key_passes INT DEFAULT 0,
    tackles INT DEFAULT 0,
    interceptions INT DEFAULT 0,
    saves INT DEFAULT 0,
    yellow_cards INT DEFAULT 0,
    red_cards INT DEFAULT 0,
    manual_rating NUMERIC(3,1) DEFAULT 7.0,
    live_overall NUMERIC(4,1) DEFAULT 60.0,
    skill_clicks JSONB DEFAULT '{}'::jsonb,
    coach_notes TEXT DEFAULT '',
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, team_side, player_id)
);

-- Safe additive migration for existing installations
ALTER TABLE public.player_manual_stats
    ADD COLUMN IF NOT EXISTS team_side TEXT DEFAULT 'home' CHECK (team_side IN ('home', 'away')),
    ADD COLUMN IF NOT EXISTS skill_clicks JSONB DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS live_overall NUMERIC(4,1) DEFAULT 60.0,
    ADD COLUMN IF NOT EXISTS pitch_x NUMERIC(4,3) DEFAULT 0.5,
    ADD COLUMN IF NOT EXISTS pitch_y NUMERIC(4,3) DEFAULT 0.5;

ALTER TABLE public.player_manual_stats
    DROP CONSTRAINT IF EXISTS player_manual_stats_user_id_player_id_key;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE conname = 'player_manual_stats_user_team_player_key'
    ) THEN
        ALTER TABLE public.player_manual_stats
            ADD CONSTRAINT player_manual_stats_user_team_player_key
            UNIQUE (user_id, team_side, player_id);
    END IF;
END $$;

-- 2. Skills Board Catalog (Default & Custom Skills per Coach)
CREATE TABLE IF NOT EXISTS public.player_skills_catalog (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    skill_id TEXT NOT NULL,
    name TEXT NOT NULL,
    category TEXT NOT NULL, -- technical, tactical, physical, mental, custom
    description TEXT DEFAULT '',
    is_custom BOOLEAN DEFAULT TRUE,
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, skill_id)
);

-- 3. Assigned Skills per Player (Proficiency 1-100 + Live Click Count)
CREATE TABLE IF NOT EXISTS public.player_assigned_skills (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    player_id TEXT NOT NULL,
    skill_id TEXT NOT NULL,
    proficiency INT DEFAULT 75 CHECK (proficiency BETWEEN 1 AND 100),
    click_count INT DEFAULT 0 CHECK (click_count >= 0),
    notes TEXT DEFAULT '',
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, player_id, skill_id)
);

-- 4. Team Match Results (Overall Results)
CREATE TABLE IF NOT EXISTS public.team_match_results (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    match_id TEXT NOT NULL,
    opponent TEXT NOT NULL,
    is_home BOOLEAN DEFAULT TRUE,
    goals_for INT DEFAULT 0,
    goals_against INT DEFAULT 0,
    competition TEXT DEFAULT '',
    notes TEXT DEFAULT '',
    match_date TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, match_id)
);

-- 5. Weekly Export Logs (Weekly Export History)
CREATE TABLE IF NOT EXISTS public.weekly_export_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    iso_week TEXT NOT NULL, -- e.g. 2026-W49
    export_format TEXT NOT NULL, -- PDF, CSV, JSON
    home_overall NUMERIC(4,1) DEFAULT 0.0,
    away_overall NUMERIC(4,1) DEFAULT 0.0,
    total_clicks INT DEFAULT 0,
    exported_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(user_id, iso_week, export_format, exported_at)
);

-- Enable Row Level Security (RLS)
ALTER TABLE public.player_manual_stats ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_skills_catalog ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.player_assigned_skills ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.team_match_results ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weekly_export_logs ENABLE ROW LEVEL SECURITY;

-- Idempotent RLS Policies: each authenticated coach manages only their own data
DROP POLICY IF EXISTS "Users manage own player stats" ON public.player_manual_stats;
CREATE POLICY "Users manage own player stats" ON public.player_manual_stats
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users manage own skills catalog" ON public.player_skills_catalog;
CREATE POLICY "Users manage own skills catalog" ON public.player_skills_catalog
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users manage own assigned skills" ON public.player_assigned_skills;
CREATE POLICY "Users manage own assigned skills" ON public.player_assigned_skills
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users manage own match results" ON public.team_match_results;
CREATE POLICY "Users manage own match results" ON public.team_match_results
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users manage own weekly export logs" ON public.weekly_export_logs;
CREATE POLICY "Users manage own weekly export logs" ON public.weekly_export_logs
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
