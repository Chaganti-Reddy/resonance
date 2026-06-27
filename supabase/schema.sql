-- ============================================================
-- Resonance Music App — Supabase Schema v2
-- Run this in the Supabase SQL editor (DROP + CREATE for fresh reset).
-- ============================================================

-- ============================================================
-- EXTENSIONS
-- ============================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================
-- DROP EXISTING TABLES (safe re-run)
-- ============================================================
DROP TABLE IF EXISTS public.episode_progress        CASCADE;
DROP TABLE IF EXISTS public.podcast_subscriptions   CASCADE;
DROP TABLE IF EXISTS public.now_playing             CASCADE;
DROP TABLE IF EXISTS public.follows                 CASCADE;
DROP TABLE IF EXISTS public.user_follows            CASCADE;
DROP TABLE IF EXISTS public.play_history            CASCADE;
DROP TABLE IF EXISTS public.listening_history       CASCADE;
DROP TABLE IF EXISTS public.playlist_songs          CASCADE;
DROP TABLE IF EXISTS public.playlists               CASCADE;
DROP TABLE IF EXISTS public.liked_songs             CASCADE;
DROP TABLE IF EXISTS public.profiles                CASCADE;
DROP TABLE IF EXISTS public.user_profiles           CASCADE;
DROP TABLE IF EXISTS public.songs                   CASCADE;

-- ============================================================
-- TABLES
-- ============================================================

-- songs: canonical track catalogue (source-agnostic)
CREATE TABLE public.songs (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    external_id     TEXT NOT NULL,
    source          TEXT NOT NULL,
    title           TEXT NOT NULL,
    artist          TEXT,
    album           TEXT,
    duration        INTEGER,
    thumbnail_url   TEXT,
    stream_url      TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE UNIQUE INDEX songs_external_source_idx ON public.songs (external_id, source);

-- profiles: public user profile (extends auth.users)
CREATE TABLE public.profiles (
    id              UUID PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
    username        TEXT UNIQUE NOT NULL,
    display_name    TEXT,
    avatar_url      TEXT,
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- liked_songs: denormalized per-user likes (no FK to songs needed)
CREATE TABLE public.liked_songs (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    external_id     TEXT NOT NULL,
    source          TEXT NOT NULL DEFAULT 'youtube',
    title           TEXT NOT NULL DEFAULT '',
    artist          TEXT DEFAULT '',
    album           TEXT,
    duration        INTEGER,
    thumbnail_url   TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, external_id, source)
);

-- playlists: user-created playlists
CREATE TABLE public.playlists (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id             UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    name                TEXT NOT NULL,
    description         TEXT,
    thumbnail_url       TEXT,
    is_public           BOOLEAN NOT NULL DEFAULT FALSE,
    is_collaborative    BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- playlist_songs: denormalized ordered tracks inside a playlist
CREATE TABLE public.playlist_songs (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    playlist_id     UUID NOT NULL REFERENCES public.playlists (id) ON DELETE CASCADE,
    external_id     TEXT NOT NULL,
    source          TEXT NOT NULL DEFAULT 'youtube',
    title           TEXT DEFAULT '',
    artist          TEXT DEFAULT '',
    album           TEXT,
    duration        INTEGER,
    thumbnail_url   TEXT,
    position        INTEGER NOT NULL DEFAULT 0,
    added_by        UUID REFERENCES auth.users (id) ON DELETE SET NULL,
    added_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (playlist_id, external_id, source)
);

-- play_history: every play event (denormalized)
CREATE TABLE public.play_history (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    external_id     TEXT NOT NULL,
    source          TEXT NOT NULL DEFAULT 'youtube',
    title           TEXT NOT NULL DEFAULT '',
    artist          TEXT DEFAULT '',
    duration_played INTEGER DEFAULT 0,
    played_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX play_history_user_played_idx ON public.play_history (user_id, played_at DESC);

-- follows: follow graph
CREATE TABLE public.follows (
    follower_id     UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    following_id    UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (follower_id, following_id),
    CHECK (follower_id <> following_id)
);

-- now_playing: live social feed — one row per user, individual columns
CREATE TABLE public.now_playing (
    user_id         UUID PRIMARY KEY REFERENCES auth.users (id) ON DELETE CASCADE,
    external_id     TEXT,
    source          TEXT,
    title           TEXT,
    artist          TEXT,
    thumbnail_url   TEXT,
    played_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- podcast_subscriptions: RSS-based podcast feeds
CREATE TABLE public.podcast_subscriptions (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    rss_url         TEXT NOT NULL,
    title           TEXT,
    author          TEXT,
    thumbnail_url   TEXT,
    description     TEXT,
    subscribed_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, rss_url)
);

-- episode_progress: resume position for podcast episodes
CREATE TABLE public.episode_progress (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID NOT NULL REFERENCES auth.users (id) ON DELETE CASCADE,
    episode_guid    TEXT NOT NULL,
    rss_url         TEXT NOT NULL,
    position        INTEGER NOT NULL DEFAULT 0,
    completed       BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, episode_guid)
);

-- ============================================================
-- ROW LEVEL SECURITY
-- ============================================================
ALTER TABLE public.songs                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles               ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.liked_songs            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.playlists              ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.playlist_songs         ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.play_history           ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.follows                ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.now_playing            ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.podcast_subscriptions  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.episode_progress       ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- RLS POLICIES
-- ============================================================

-- songs: readable by all authenticated users
CREATE POLICY "songs_select_all" ON public.songs FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "songs_insert_all" ON public.songs FOR INSERT TO authenticated WITH CHECK (TRUE);
CREATE POLICY "songs_update_all" ON public.songs FOR UPDATE TO authenticated USING (TRUE);

-- profiles
CREATE POLICY "profiles_select_all" ON public.profiles FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "profiles_insert_own" ON public.profiles FOR INSERT TO authenticated WITH CHECK (id = auth.uid());
CREATE POLICY "profiles_update_own" ON public.profiles FOR UPDATE TO authenticated USING (id = auth.uid()) WITH CHECK (id = auth.uid());

-- liked_songs
CREATE POLICY "liked_songs_select_own" ON public.liked_songs FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "liked_songs_insert_own" ON public.liked_songs FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "liked_songs_delete_own" ON public.liked_songs FOR DELETE TO authenticated USING (user_id = auth.uid());

-- playlists
CREATE POLICY "playlists_select_public_or_own" ON public.playlists FOR SELECT TO authenticated USING (is_public = TRUE OR user_id = auth.uid());
CREATE POLICY "playlists_insert_own" ON public.playlists FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "playlists_update_own" ON public.playlists FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "playlists_delete_own" ON public.playlists FOR DELETE TO authenticated USING (user_id = auth.uid());

-- playlist_songs
CREATE POLICY "playlist_songs_select" ON public.playlist_songs FOR SELECT TO authenticated
    USING (EXISTS (SELECT 1 FROM public.playlists p WHERE p.id = playlist_id AND (p.is_public = TRUE OR p.user_id = auth.uid())));
CREATE POLICY "playlist_songs_insert" ON public.playlist_songs FOR INSERT TO authenticated
    WITH CHECK (EXISTS (SELECT 1 FROM public.playlists p WHERE p.id = playlist_id AND (p.user_id = auth.uid() OR p.is_collaborative = TRUE)));
CREATE POLICY "playlist_songs_delete_owner" ON public.playlist_songs FOR DELETE TO authenticated
    USING (EXISTS (SELECT 1 FROM public.playlists p WHERE p.id = playlist_id AND p.user_id = auth.uid()));

-- play_history
CREATE POLICY "play_history_select_own" ON public.play_history FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "play_history_insert_own" ON public.play_history FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "play_history_delete_own" ON public.play_history FOR DELETE TO authenticated USING (user_id = auth.uid());

-- follows
CREATE POLICY "follows_select_all" ON public.follows FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "follows_insert_own" ON public.follows FOR INSERT TO authenticated WITH CHECK (follower_id = auth.uid());
CREATE POLICY "follows_delete_own" ON public.follows FOR DELETE TO authenticated USING (follower_id = auth.uid());

-- now_playing
CREATE POLICY "now_playing_select_all" ON public.now_playing FOR SELECT TO authenticated USING (TRUE);
CREATE POLICY "now_playing_insert_own" ON public.now_playing FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "now_playing_update_own" ON public.now_playing FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "now_playing_delete_own" ON public.now_playing FOR DELETE TO authenticated USING (user_id = auth.uid());

-- podcast_subscriptions
CREATE POLICY "podcast_subs_select_own" ON public.podcast_subscriptions FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "podcast_subs_insert_own" ON public.podcast_subscriptions FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "podcast_subs_delete_own" ON public.podcast_subscriptions FOR DELETE TO authenticated USING (user_id = auth.uid());

-- episode_progress
CREATE POLICY "episode_progress_select_own" ON public.episode_progress FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "episode_progress_insert_own" ON public.episode_progress FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "episode_progress_update_own" ON public.episode_progress FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- ============================================================
-- TRIGGER: auto-create profile on new auth.users insert
-- ============================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    base_username TEXT;
    final_username TEXT;
    counter        INTEGER := 0;
BEGIN
    base_username := LOWER(SPLIT_PART(COALESCE(NEW.email, NEW.id::TEXT), '@', 1));
    base_username := REGEXP_REPLACE(base_username, '[^a-z0-9_]', '', 'g');
    IF LENGTH(base_username) < 3 THEN
        base_username := 'user_' || SUBSTR(NEW.id::TEXT, 1, 8);
    END IF;

    final_username := base_username;

    LOOP
        EXIT WHEN NOT EXISTS (SELECT 1 FROM public.profiles WHERE username = final_username);
        counter := counter + 1;
        final_username := base_username || counter::TEXT;
    END LOOP;

    INSERT INTO public.profiles (id, username, display_name, avatar_url)
    VALUES (
        NEW.id,
        final_username,
        COALESCE(NEW.raw_user_meta_data->>'full_name', final_username),
        NEW.raw_user_meta_data->>'avatar_url'
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_new_user();

-- ============================================================
-- TRIGGERS: auto-update updated_at
-- ============================================================
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS playlists_updated_at ON public.playlists;
CREATE TRIGGER playlists_updated_at BEFORE UPDATE ON public.playlists
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS episode_progress_updated_at ON public.episode_progress;
CREATE TRIGGER episode_progress_updated_at BEFORE UPDATE ON public.episode_progress
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS profiles_updated_at ON public.profiles;
CREATE TRIGGER profiles_updated_at BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================
-- REALTIME: enable for now_playing (social feed live updates)
-- ============================================================
ALTER PUBLICATION supabase_realtime ADD TABLE public.now_playing;

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX liked_songs_user_idx ON public.liked_songs (user_id, created_at DESC);
CREATE INDEX playlists_user_idx ON public.playlists (user_id, updated_at DESC);
CREATE INDEX playlist_songs_playlist_pos_idx ON public.playlist_songs (playlist_id, position);
CREATE INDEX follows_follower_idx ON public.follows (follower_id);
CREATE INDEX follows_following_idx ON public.follows (following_id);
CREATE INDEX podcast_subs_user_idx ON public.podcast_subscriptions (user_id);
CREATE INDEX episode_progress_user_idx ON public.episode_progress (user_id, updated_at DESC);
