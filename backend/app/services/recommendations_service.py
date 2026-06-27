import asyncio
import logging
from datetime import datetime, timedelta, timezone

from app.models.song import Song
from app.services import music_orchestrator, preferences_service, radio_service

logger = logging.getLogger(__name__)

# ── Signal weights ─────────────────────────────────────────────────────────────
#
# Calibration rationale:
#   W_LIKED          — user explicitly hit the heart button: strongest signal
#   W_PLAYLIST       — user curated this into a playlist: very strong intent
#   W_ARTIST_HISTORY — normalized play-count for artist: proportional engagement
#   W_LIKED_ARTIST   — artist of a liked/playlist song: good proxy
#   W_FRIEND_ARTIST  — friend is listening to this artist: social signal
#   W_PREF_ARTIST    — onboarding preference: moderate (could be stale)
#   W_PREF_GENRE     — genre text match: weakest (approximate)
#
W_LIKED          = 5.0
W_PLAYLIST       = 4.0
W_ARTIST_HISTORY = 3.0
W_LIKED_ARTIST   = 2.0
W_FRIEND_ARTIST  = 1.5
W_PREF_ARTIST    = 1.0
W_PREF_GENRE     = 0.5

MAX_ARTIST_RECS  = 3   # diversity cap: max songs per artist in final output
MAX_SEEDS        = 10  # total seeds fed to radio


async def get_recommendations(
    user_id: str,
    supabase_client,
    limit: int = 20,
    offset: int = 0,
    country: str | None = None,
    artist_hints: list[str] | None = None,
) -> list[Song]:
    """
    Multi-signal personalised recommendations.

    Data signals:
      1. play_history   — top-played songs (30d) as radio seeds; artist freq for scoring
      2. liked_songs    — seeds (recently liked) + liked_ids + liked_artists for scoring
      3. playlist_songs — seeds (recently added) + playlist_ids + playlist_artists for scoring
      4. follows        — friend_ids → now_playing + play_history for social score
      5. user_prefs     — liked_genres/liked_artists always applied (not just cold-start)
      6. recent (7d)    — excluded from candidates to avoid repetition

    Candidate pool:
      - radio_service.get_radio() for each seed (5 candidates/seed)
      - Invidious search for: top artist, top liked artist, top genre, top friend artist

    Scoring per candidate (cumulative):
      +5.0   in liked_ids
      +4.0   in playlist_song_ids
      +3.0 * (artist_freq / max_freq)   artist play frequency
      +2.0   artist in liked_artists or playlist_artists
      +1.5 * min(friend_count/5, 1)   artist in friends' listening
      +1.0   artist in pref_artists
      +0.5   genre text match in pref_genres

    Diversity: max MAX_ARTIST_RECS songs per artist in final output.
    """
    now = datetime.now(timezone.utc)
    thirty_days_ago = (now - timedelta(days=30)).isoformat()
    seven_days_ago  = (now - timedelta(days=7)).isoformat()

    # ── Step 1: Fetch all DB signals (sync Supabase calls) ─────────────────────
    history_rows: list[dict] = []
    liked_rows: list[dict] = []
    playlist_song_rows: list[dict] = []
    friend_ids: list[str] = []
    prefs: dict = {}
    recent_external_ids: set[str] = set()

    try:
        resp = (
            supabase_client.table("play_history")
            .select("external_id, source, title, artist")
            .eq("user_id", user_id)
            .gte("played_at", thirty_days_ago)
            .execute()
        )
        raw_rows = resp.data or []
        # Count plays per track and deduplicate in Python
        # (PostgREST aggregate functions disabled on this project)
        play_counts: dict[str, int] = {}
        row_map: dict[str, dict] = {}
        for row in raw_rows:
            eid = row.get("external_id", "")
            if not eid:
                continue
            play_counts[eid] = play_counts.get(eid, 0) + 1
            if eid not in row_map:
                row_map[eid] = row
        history_rows = sorted(
            [{**row_map[eid], "play_count": cnt} for eid, cnt in play_counts.items()],
            key=lambda x: x["play_count"],
            reverse=True,
        )[:10]
    except Exception as exc:
        logger.warning("fetch history failed for %s: %s", user_id, exc)

    try:
        resp = (
            supabase_client.table("liked_songs")
            .select("external_id, source, artist")
            .eq("user_id", user_id)
            .order("created_at", desc=True)
            .limit(30)
            .execute()
        )
        liked_rows = resp.data or []
    except Exception as exc:
        logger.warning("fetch liked failed for %s: %s", user_id, exc)

    try:
        pl_resp = (
            supabase_client.table("playlists")
            .select("id")
            .eq("user_id", user_id)
            .execute()
        )
        playlist_ids = [r["id"] for r in (pl_resp.data or [])]
        if playlist_ids:
            ps_resp = (
                supabase_client.table("playlist_songs")
                .select("external_id, source, artist")
                .in_("playlist_id", playlist_ids)
                .order("added_at", desc=True)
                .limit(50)
                .execute()
            )
            playlist_song_rows = ps_resp.data or []
    except Exception as exc:
        logger.warning("fetch playlist songs failed for %s: %s", user_id, exc)

    try:
        follows_resp = (
            supabase_client.table("follows")
            .select("following_id")
            .eq("follower_id", user_id)
            .limit(10)
            .execute()
        )
        friend_ids = [r["following_id"] for r in (follows_resp.data or [])]
    except Exception as exc:
        logger.warning("fetch friend_ids failed for %s: %s", user_id, exc)

    try:
        prefs = await preferences_service.get_preferences(user_id) or {}
    except Exception as exc:
        logger.warning("fetch preferences failed for %s: %s", user_id, exc)

    try:
        recent_resp = (
            supabase_client.table("play_history")
            .select("external_id")
            .eq("user_id", user_id)
            .gte("played_at", seven_days_ago)
            .execute()
        )
        for row in (recent_resp.data or []):
            recent_external_ids.add(row.get("external_id", ""))
    except Exception as exc:
        logger.warning("fetch recent history failed for %s: %s", user_id, exc)

    # ── Step 2: Friends' listening signal ──────────────────────────────────────
    # now_playing rows count double (currently listening), history rows count once
    friend_artist_counts: dict[str, int] = {}
    if friend_ids:
        try:
            np_resp = (
                supabase_client.table("now_playing")
                .select("artist")
                .in_("user_id", friend_ids[:10])
                .execute()
            )
            for row in (np_resp.data or []):
                a = (row.get("artist") or "").strip()
                if a:
                    friend_artist_counts[a] = friend_artist_counts.get(a, 0) + 2
        except Exception as exc:
            logger.warning("fetch friends now_playing failed: %s", exc)

        try:
            fh_resp = (
                supabase_client.table("play_history")
                .select("artist")
                .in_("user_id", friend_ids[:5])
                .gte("played_at", seven_days_ago)
                .limit(100)
                .execute()
            )
            for row in (fh_resp.data or []):
                a = (row.get("artist") or "").strip()
                if a:
                    friend_artist_counts[a] = friend_artist_counts.get(a, 0) + 1
        except Exception as exc:
            logger.warning("fetch friends history failed: %s", exc)

    # ── Step 3: Build scoring lookups ──────────────────────────────────────────
    liked_ids: set[str]         = {r.get("external_id", "") for r in liked_rows}
    liked_artists: set[str]     = {r.get("artist", "").strip() for r in liked_rows if r.get("artist")}
    playlist_song_ids: set[str] = {r.get("external_id", "") for r in playlist_song_rows}
    playlist_artists: set[str]  = {r.get("artist", "").strip() for r in playlist_song_rows if r.get("artist")}

    pref_artists: set[str] = {a.strip() for a in (prefs.get("liked_artists") or [])}
    pref_genres:  set[str] = {g.strip().lower() for g in (prefs.get("liked_genres") or [])}
    # Merge client-side artist hints into pref_artists (same weight, boosts without double-counting)
    if artist_hints:
        pref_artists.update(a.strip() for a in artist_hints if a.strip())

    # Artist play-frequency map (weighted by play_count)
    artist_play_freq: dict[str, int] = {}
    for row in history_rows:
        a  = (row.get("artist") or "").strip()
        pc = int(row.get("play_count") or 1)
        if a:
            artist_play_freq[a] = artist_play_freq.get(a, 0) + pc
    max_freq = max(artist_play_freq.values(), default=1)

    # ── Step 4: Build seeds ────────────────────────────────────────────────────
    # Priority: top-played history (5) → recently liked (3) → recently playlisted (2)
    seeds: list[tuple[str, str]] = []
    seen_seed_ids: set[str] = set()

    for row in sorted(history_rows, key=lambda x: int(x.get("play_count") or 0), reverse=True)[:5]:
        eid = row.get("external_id", "")
        if eid and eid not in seen_seed_ids:
            seeds.append((eid, row.get("source", "youtube")))
            seen_seed_ids.add(eid)

    for row in liked_rows[:3]:
        eid = row.get("external_id", "")
        if eid and eid not in seen_seed_ids:
            seeds.append((eid, row.get("source", "youtube")))
            seen_seed_ids.add(eid)

    for row in playlist_song_rows[:2]:
        eid = row.get("external_id", "")
        if eid and eid not in seen_seed_ids:
            seeds.append((eid, row.get("source", "youtube")))
            seen_seed_ids.add(eid)

    # ── Cold start: no seeds at all → use preferences / trending ──────────────
    if not seeds:
        results = await _cold_start(prefs, limit + offset, country=country, artist_hints=artist_hints or [])
        return results[offset:offset + limit]

    # ── Step 5: Gather candidates (async, parallel) ────────────────────────────
    tasks: list = [radio_service.get_radio(eid, src, 5) for eid, src in seeds]

    # Additional Invidious search queries (deduped, max 6)
    search_queries: list[str] = []
    if artist_play_freq:
        search_queries.append(max(artist_play_freq, key=lambda k: artist_play_freq.get(k, 0)))
    if liked_artists:
        la = next(iter(liked_artists - set(search_queries)), None)
        if la:
            search_queries.append(la)
    if pref_genres:
        search_queries.append(f"{next(iter(pref_genres))} music 2025")
    if friend_artist_counts:
        fa = max(friend_artist_counts, key=lambda k: friend_artist_counts.get(k, 0))
        if fa not in search_queries:
            search_queries.append(fa)
    # Country-specific query boosts regional content
    if country:
        country_q = f"top music hits {country} 2025"
        if country_q not in search_queries:
            search_queries.append(country_q)
    # Artist hints from Flutter (top artists from liked+history on client side)
    if artist_hints:
        for ah in artist_hints[:2]:
            if ah and ah not in search_queries:
                search_queries.append(ah)

    seen_queries: set[str] = set()
    for q in search_queries:
        if q and q not in seen_queries:
            tasks.append(music_orchestrator.search(q, limit=8, fast=True))
            seen_queries.add(q)
            if len(seen_queries) >= 6:
                break

    all_results = await asyncio.gather(*tasks, return_exceptions=True)

    # ── Step 6: Score and rank candidates ─────────────────────────────────────
    seen_ids: set[str] = seen_seed_ids.copy()
    candidates: list[tuple[Song, float]] = []

    for result in all_results:
        if not isinstance(result, list):
            continue
        for song in result:
            if song.external_id in seen_ids or song.external_id in recent_external_ids:
                continue
            seen_ids.add(song.external_id)

            score = 0.0
            artist = (song.artist or "").strip()

            # Explicit curation
            if song.external_id in liked_ids:
                score += W_LIKED
            if song.external_id in playlist_song_ids:
                score += W_PLAYLIST

            # Artist engagement
            if artist and artist in artist_play_freq:
                score += W_ARTIST_HISTORY * (artist_play_freq[artist] / max_freq)
            if artist in liked_artists or artist in playlist_artists:
                score += W_LIKED_ARTIST

            # Social signal
            if artist in friend_artist_counts:
                score += W_FRIEND_ARTIST * min(friend_artist_counts[artist] / 5.0, 1.0)

            # Preference alignment
            if artist in pref_artists:
                score += W_PREF_ARTIST
            combined = (song.title + " " + artist).lower()
            for genre in pref_genres:
                if genre in combined:
                    score += W_PREF_GENRE
                    break

            candidates.append((song, score))

    candidates.sort(key=lambda x: x[1], reverse=True)

    # ── Step 7: Apply per-artist diversity cap ─────────────────────────────────
    # Need offset+limit candidates to support phase-2 pagination.
    target = offset + limit
    artist_count: dict[str, int] = {}
    recommendations: list[Song] = []
    for song, _ in candidates:
        a = (song.artist or "unknown").strip()
        if artist_count.get(a, 0) >= MAX_ARTIST_RECS:
            continue
        artist_count[a] = artist_count.get(a, 0) + 1
        recommendations.append(song)
        if len(recommendations) >= target:
            break

    # ── Step 8: Pad if short ───────────────────────────────────────────────────
    if len(recommendations) < target:
        try:
            fallback = (
                max(artist_play_freq, key=lambda k: artist_play_freq.get(k, 0))
                if artist_play_freq
                else "top music hits 2025"
            )
            extra = await music_orchestrator.search(fallback, limit=target - len(recommendations), fast=True)
            for s in extra:
                if s.external_id not in seen_ids and s.external_id not in recent_external_ids:
                    recommendations.append(s)
                    seen_ids.add(s.external_id)
                    if len(recommendations) >= target:
                        break
        except Exception as exc:
            logger.warning("pad recommendations failed: %s", exc)

    return recommendations[offset:offset + limit]


async def _cold_start(
    prefs: dict,
    limit: int,
    country: str | None = None,
    artist_hints: list[str] | None = None,
) -> list[Song]:
    """No listening history — seed from onboarding preferences, country, and artist hints."""
    try:
        liked_artists = list(prefs.get("liked_artists") or [])
        liked_genres  = prefs.get("liked_genres") or []
        # Merge client-side artist hints (from liked songs on device before cold-start ends)
        if artist_hints:
            for ah in artist_hints:
                if ah and ah not in liked_artists:
                    liked_artists.append(ah)
        parts = liked_artists[:2] + [f"{g} music" for g in liked_genres[:2]]
        country_suffix = f" {country}" if country else ""
        query = (" ".join(parts[:3]) if parts else f"top music hits 2025") + country_suffix
        return await music_orchestrator.search(query, limit=limit, fast=True)
    except Exception:
        try:
            country_suffix = f" {country}" if country else ""
            return await music_orchestrator.search(f"top music hits 2025{country_suffix}", limit=limit, fast=True)
        except Exception:
            return []
