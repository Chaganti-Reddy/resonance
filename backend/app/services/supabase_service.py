"""
Supabase service — async wrapper around the Supabase Python client.

All methods use the service role key so they bypass Row Level Security.
Auth is handled at the API layer; here we trust the user_id is already
verified by the JWT middleware.

Table schema (denormalized — no song_id FK joins needed):
  songs              (id uuid pk, external_id, source, title, artist, album, duration, thumbnail_url, stream_url)
  liked_songs        (id, user_id, external_id, source, title, artist, album, duration, thumbnail_url, created_at)
  playlists          (id, user_id, name, description, thumbnail_url, is_public, is_collaborative, created_at, updated_at)
  playlist_songs     (id, playlist_id, external_id, source, title, artist, duration, thumbnail_url, position, added_by, added_at)
  play_history       (id, user_id, external_id, source, title, artist, duration_played, played_at)
  profiles           (id pk references auth.users, username, display_name, avatar_url, updated_at)
  follows            (follower_id, following_id, created_at)
  now_playing        (user_id pk, external_id, source, title, artist, thumbnail_url, played_at)
  podcast_subscriptions (id, user_id, rss_url, title, author, thumbnail_url, description, subscribed_at)
  episode_progress   (id, user_id, episode_guid, rss_url, position, completed, updated_at)
"""

import logging
from datetime import datetime, timezone
from typing import Any, Optional

from supabase import Client, create_client

from app.config import get_settings
from app.models.playlist import Playlist
from app.models.podcast import Podcast, PodcastEpisode
from app.models.song import Song
from app.models.user import NowPlayingActivity, UserProfile

logger = logging.getLogger(__name__)

_client: Optional[Client] = None


def get_client() -> Client:
    """Return (or lazily create) the Supabase service-role client."""
    global _client
    if _client is None:
        settings = get_settings()
        _client = create_client(settings.supabase_url, settings.supabase_service_key)
    return _client


# ---------------------------------------------------------------------------
# Song upsert helper
# ---------------------------------------------------------------------------


def _song_row(song: Song) -> dict:
    return {
        "external_id": song.external_id,
        "source": song.source,
        "title": song.title,
        "artist": song.artist,
        "album": song.album,
        "duration": song.duration,
        "thumbnail_url": song.thumbnail_url,
        "stream_url": song.stream_url,
    }


async def upsert_song(song: Song) -> None:
    """Upsert a song into the songs catalogue table."""
    try:
        db = get_client()
        db.table("songs").upsert(
            _song_row(song),
            on_conflict="external_id,source",
        ).execute()
    except Exception as exc:
        logger.warning("Failed to upsert song %s: %s", song.external_id, exc)


# ---------------------------------------------------------------------------
# Liked Songs
# ---------------------------------------------------------------------------


async def get_liked_songs(user_id: str) -> list[Song]:
    try:
        db = get_client()
        response = (
            db.table("liked_songs")
            .select("*")
            .eq("user_id", user_id)
            .order("created_at", desc=True)
            .execute()
        )
        songs = []
        for row in (response.data or []):
            try:
                song = Song(
                    id=row.get("external_id", ""),
                    external_id=row.get("external_id", ""),
                    source=row.get("source", "youtube"),
                    title=row.get("title", ""),
                    artist=row.get("artist", ""),
                    album=row.get("album"),
                    duration=row.get("duration"),
                    thumbnail_url=row.get("thumbnail_url", ""),
                )
                song.is_liked = True
                songs.append(song)
            except Exception:
                pass
        return songs
    except Exception as exc:
        logger.error("get_liked_songs failed for %s: %s", user_id, exc)
        return []


async def like_song(user_id: str, song: Song) -> None:
    await upsert_song(song)
    db = get_client()
    db.table("liked_songs").upsert(
        {
            "user_id": user_id,
            "external_id": song.external_id,
            "source": song.source,
            "title": song.title,
            "artist": song.artist,
            "album": song.album,
            "duration": song.duration,
            "thumbnail_url": song.thumbnail_url,
        },
        on_conflict="user_id,external_id,source",
    ).execute()


async def unlike_song(user_id: str, external_id: str) -> None:
    db = get_client()
    db.table("liked_songs").delete().eq("user_id", user_id).eq("external_id", external_id).execute()


# ---------------------------------------------------------------------------
# Playlists
# ---------------------------------------------------------------------------


def _row_to_playlist(row: dict) -> Optional[Playlist]:
    try:
        songs_data = row.pop("playlist_songs", []) or []
        songs = []
        for ps in songs_data:
            try:
                songs.append(Song(
                    id=ps.get("external_id", ""),
                    external_id=ps.get("external_id", ""),
                    source=ps.get("source", "youtube"),
                    title=ps.get("title", ""),
                    artist=ps.get("artist", ""),
                    duration=ps.get("duration"),
                    thumbnail_url=ps.get("thumbnail_url", ""),
                ))
            except Exception:
                pass
        created_at = row.get("created_at") or datetime.now(timezone.utc).isoformat()
        if isinstance(created_at, str):
            created_at = datetime.fromisoformat(created_at.replace("Z", "+00:00"))
        return Playlist(
            id=row["id"],
            user_id=row["user_id"],
            name=row["name"],
            description=row.get("description"),
            thumbnail_url=row.get("thumbnail_url"),
            is_public=row.get("is_public", False),
            is_collaborative=row.get("is_collaborative", False),
            songs=songs,
            created_at=created_at,
        )
    except Exception as exc:
        logger.debug("_row_to_playlist failed: %s", exc)
        return None


async def get_playlists(user_id: str) -> list[Playlist]:
    try:
        db = get_client()
        response = (
            db.table("playlists")
            .select("*, playlist_songs(*)")
            .eq("user_id", user_id)
            .order("created_at", desc=True)
            .execute()
        )
        playlists = []
        for row in (response.data or []):
            pl = _row_to_playlist(dict(row))
            if pl:
                playlists.append(pl)
        return playlists
    except Exception as exc:
        logger.error("get_playlists failed for %s: %s", user_id, exc)
        return []


async def create_playlist(
    user_id: str,
    name: str,
    description: Optional[str] = None,
    is_public: bool = False,
    is_collaborative: bool = False,
) -> Optional[Playlist]:
    try:
        db = get_client()
        response = (
            db.table("playlists")
            .insert(
                {
                    "user_id": user_id,
                    "name": name,
                    "description": description,
                    "is_public": is_public,
                    "is_collaborative": is_collaborative,
                }
            )
            .execute()
        )
        row = (response.data or [{}])[0]
        created_at = row.get("created_at") or datetime.now(timezone.utc).isoformat()
        if isinstance(created_at, str):
            created_at = datetime.fromisoformat(created_at.replace("Z", "+00:00"))
        return Playlist(
            id=row["id"],
            user_id=user_id,
            name=name,
            description=description,
            is_public=is_public,
            is_collaborative=is_collaborative,
            songs=[],
            created_at=created_at,
        )
    except Exception as exc:
        logger.error("create_playlist failed: %s", exc)
        return None


async def get_playlist(playlist_id: str, user_id: str) -> Optional[Playlist]:
    try:
        db = get_client()
        response = (
            db.table("playlists")
            .select("*, playlist_songs(*)")
            .eq("id", playlist_id)
            .eq("user_id", user_id)
            .single()
            .execute()
        )
        if not response.data:
            return None
        return _row_to_playlist(dict(response.data))
    except Exception as exc:
        logger.error("get_playlist %s failed: %s", playlist_id, exc)
        return None


async def update_playlist(
    playlist_id: str,
    user_id: str,
    updates: dict[str, Any],
) -> Optional[Playlist]:
    try:
        db = get_client()
        db.table("playlists").update(updates).eq("id", playlist_id).eq("user_id", user_id).execute()
        return await get_playlist(playlist_id, user_id)
    except Exception as exc:
        logger.error("update_playlist %s failed: %s", playlist_id, exc)
        return None


async def delete_playlist(playlist_id: str, user_id: str) -> bool:
    try:
        db = get_client()
        db.table("playlists").delete().eq("id", playlist_id).eq("user_id", user_id).execute()
        return True
    except Exception as exc:
        logger.error("delete_playlist %s failed: %s", playlist_id, exc)
        return False


async def add_song_to_playlist(playlist_id: str, user_id: str, song: Song) -> bool:
    await upsert_song(song)
    try:
        db = get_client()
        # Determine next position
        pos_response = (
            db.table("playlist_songs")
            .select("position")
            .eq("playlist_id", playlist_id)
            .order("position", desc=True)
            .limit(1)
            .execute()
        )
        position = 0
        if pos_response.data:
            position = (pos_response.data[0].get("position") or 0) + 1

        db.table("playlist_songs").upsert(
            {
                "playlist_id": playlist_id,
                "external_id": song.external_id,
                "source": song.source,
                "title": song.title,
                "artist": song.artist,
                "duration": song.duration,
                "thumbnail_url": song.thumbnail_url,
                "position": position,
            },
            on_conflict="playlist_id,external_id,source",
        ).execute()
        return True
    except Exception as exc:
        logger.error("add_song_to_playlist failed: %s", exc)
        return False


async def remove_song_from_playlist(playlist_id: str, user_id: str, external_id: str) -> bool:
    try:
        db = get_client()
        db.table("playlist_songs").delete().eq("playlist_id", playlist_id).eq("external_id", external_id).execute()
        return True
    except Exception as exc:
        logger.error("remove_song_from_playlist failed: %s", exc)
        return False


# ---------------------------------------------------------------------------
# Play History
# ---------------------------------------------------------------------------


async def add_to_history(user_id: str, song: Song, duration_played: int) -> None:
    await upsert_song(song)
    try:
        db = get_client()
        db.table("play_history").insert(
            {
                "user_id": user_id,
                "external_id": song.external_id,
                "source": song.source,
                "title": song.title,
                "artist": song.artist,
                "duration_played": duration_played,
                "played_at": datetime.now(timezone.utc).isoformat(),
            }
        ).execute()
    except Exception as exc:
        logger.error("add_to_history failed: %s", exc)


async def get_top_played(user_id: str, limit: int = 20, days: int = 90) -> list[Song]:
    """Return user's most-played songs in the last N days, with thumbnails from songs catalogue."""
    from datetime import timedelta
    try:
        db = get_client()
        cutoff = (datetime.now(timezone.utc) - timedelta(days=days)).isoformat()
        response = (
            db.table("play_history")
            .select("external_id, source, title, artist")
            .eq("user_id", user_id)
            .gte("played_at", cutoff)
            .execute()
        )
        counts: dict[str, int] = {}
        song_rows: dict[str, dict] = {}
        for row in (response.data or []):
            eid = row.get("external_id", "")
            if not eid:
                continue
            counts[eid] = counts.get(eid, 0) + 1
            if eid not in song_rows:
                song_rows[eid] = row

        if not counts:
            return []

        top_eids = sorted(counts.keys(), key=lambda x: counts[x], reverse=True)[:limit]

        # Look up thumbnails from songs catalogue
        thumbnails: dict[str, str] = {}
        try:
            songs_resp = (
                db.table("songs")
                .select("external_id, thumbnail_url, duration")
                .in_("external_id", top_eids)
                .execute()
            )
            for row in (songs_resp.data or []):
                thumbnails[row.get("external_id", "")] = row.get("thumbnail_url", "")
        except Exception:
            pass

        songs = []
        for eid in top_eids:
            row = song_rows[eid]
            try:
                songs.append(Song(
                    id=eid,
                    external_id=eid,
                    source=row.get("source", "youtube"),
                    title=row.get("title", ""),
                    artist=row.get("artist", ""),
                    duration=0,
                    thumbnail_url=thumbnails.get(eid, ""),
                ))
            except Exception:
                pass
        return songs
    except Exception as exc:
        logger.warning("get_top_played failed for %s: %s", user_id, exc)
        return []


async def get_history(user_id: str, limit: int = 50) -> list[Song]:
    try:
        db = get_client()
        response = (
            db.table("play_history")
            .select("external_id, source, title, artist, played_at")
            .eq("user_id", user_id)
            .order("played_at", desc=True)
            .limit(limit)
            .execute()
        )
        songs = []
        for row in (response.data or []):
            try:
                songs.append(
                    Song(
                        id=row.get("external_id", ""),
                        external_id=row.get("external_id", ""),
                        source=row.get("source", "youtube"),
                        title=row.get("title", ""),
                        artist=row.get("artist", ""),
                        duration=0,
                        thumbnail_url="",
                    )
                )
            except Exception:
                pass
        return songs
    except Exception as exc:
        logger.error("get_history failed: %s", exc)
        return []


# ---------------------------------------------------------------------------
# User Profile
# ---------------------------------------------------------------------------


async def get_profile(user_id: str) -> Optional[UserProfile]:
    try:
        db = get_client()
        response = (
            db.table("profiles")  # schema table name: profiles
            .select("*")
            .eq("id", user_id)
            .single()
            .execute()
        )
        if not response.data:
            return None
        row = response.data
        return UserProfile(
            id=user_id,
            username=row.get("username"),
            display_name=row.get("display_name"),
            avatar_url=row.get("avatar_url"),
        )
    except Exception as exc:
        logger.debug("get_profile %s failed: %s", user_id, exc)
        return None


async def upsert_profile(profile: UserProfile) -> None:
    try:
        db = get_client()
        db.table("profiles").upsert(
            {
                "id": profile.id,
                "username": profile.username,
                "display_name": profile.display_name,
                "avatar_url": profile.avatar_url,
                "updated_at": datetime.now(timezone.utc).isoformat(),
            },
            on_conflict="id",
        ).execute()
    except Exception as exc:
        logger.warning("upsert_profile failed: %s", exc)


async def search_users(query: str) -> list[UserProfile]:
    try:
        db = get_client()
        response = (
            db.table("profiles")
            .select("*")
            .or_(f"username.ilike.%{query}%,display_name.ilike.%{query}%")
            .limit(20)
            .execute()
        )
        users = []
        for row in (response.data or []):
            users.append(
                UserProfile(
                    id=row["id"],
                    username=row.get("username"),
                    display_name=row.get("display_name"),
                    avatar_url=row.get("avatar_url"),
                )
            )
        return users
    except Exception as exc:
        logger.error("search_users failed: %s", exc)
        return []


# ---------------------------------------------------------------------------
# Social
# ---------------------------------------------------------------------------


async def follow_user(follower_id: str, following_id: str) -> bool:
    try:
        db = get_client()
        db.table("follows").upsert(
            {"follower_id": follower_id, "following_id": following_id},
            on_conflict="follower_id,following_id",
        ).execute()
        return True
    except Exception as exc:
        logger.error("follow_user failed: %s", exc)
        return False


async def unfollow_user(follower_id: str, following_id: str) -> bool:
    try:
        db = get_client()
        db.table("follows").delete().eq("follower_id", follower_id).eq("following_id", following_id).execute()
        return True
    except Exception as exc:
        logger.error("unfollow_user failed: %s", exc)
        return False


async def get_friends(user_id: str) -> list[UserProfile]:
    """Return list of users that `user_id` is following."""
    try:
        db = get_client()
        follows_resp = (
            db.table("follows")
            .select("following_id")
            .eq("follower_id", user_id)
            .execute()
        )
        following_ids = [r["following_id"] for r in (follows_resp.data or [])]
        if not following_ids:
            return []
        profiles_resp = (
            db.table("profiles")
            .select("*")
            .in_("id", following_ids)
            .execute()
        )
        users = []
        for row in (profiles_resp.data or []):
            users.append(UserProfile(
                id=row["id"],
                username=row.get("username"),
                display_name=row.get("display_name"),
                avatar_url=row.get("avatar_url"),
            ))
        return users
    except Exception as exc:
        logger.error("get_friends failed: %s", exc)
        return []


async def update_now_playing(user_id: str, song: Optional[Song]) -> None:
    """Upsert the user's current now-playing state."""
    try:
        db = get_client()
        if song is None:
            db.table("now_playing").delete().eq("user_id", user_id).execute()
            return

        db.table("now_playing").upsert(
            {
                "user_id": user_id,
                "external_id": song.external_id,
                "source": song.source,
                "title": song.title,
                "artist": song.artist,
                "thumbnail_url": song.thumbnail_url,
                "played_at": datetime.now(timezone.utc).isoformat(),
            },
            on_conflict="user_id",
        ).execute()
    except Exception as exc:
        logger.error("update_now_playing failed: %s", exc)


async def get_feed(user_id: str) -> list[NowPlayingActivity]:
    """Return the now-playing activity of all users that `user_id` follows."""
    try:
        db = get_client()
        # Get following list
        follows_resp = (
            db.table("follows")
            .select("following_id")
            .eq("follower_id", user_id)
            .execute()
        )
        following_ids = [r["following_id"] for r in (follows_resp.data or [])]
        if not following_ids:
            return []

        # Get now_playing for those users
        feed_resp = (
            db.table("now_playing")
            .select("*")
            .in_("user_id", following_ids)
            .order("played_at", desc=True)
            .execute()
        )

        # Fetch profiles for the user_ids in the feed
        profiles_resp = (
            db.table("profiles")
            .select("*")
            .in_("id", following_ids)
            .execute()
        )
        profiles_map: dict[str, dict] = {r["id"]: r for r in (profiles_resp.data or [])}

        activities = []
        for row in (feed_resp.data or []):
            try:
                profile_data = profiles_map.get(row["user_id"], {})
                user_profile = UserProfile(
                    id=row["user_id"],
                    username=profile_data.get("username"),
                    display_name=profile_data.get("display_name"),
                    avatar_url=profile_data.get("avatar_url"),
                )
                song = None
                if row.get("external_id"):
                    song = Song(
                        id=row.get("external_id", ""),
                        external_id=row.get("external_id", ""),
                        source=row.get("source", "youtube"),
                        title=row.get("title", ""),
                        artist=row.get("artist", ""),
                        duration=0,
                        thumbnail_url=row.get("thumbnail_url", ""),
                    )
                played_at_raw = row.get("played_at") or datetime.now(timezone.utc).isoformat()
                if isinstance(played_at_raw, str):
                    played_at = datetime.fromisoformat(played_at_raw.replace("Z", "+00:00"))
                else:
                    played_at = played_at_raw
                activities.append(NowPlayingActivity(user=user_profile, song=song, played_at=played_at))
            except Exception as exc:
                logger.debug("Failed to parse feed row: %s", exc)

        return activities
    except Exception as exc:
        logger.error("get_feed failed: %s", exc)
        return []


# ---------------------------------------------------------------------------
# Podcast Subscriptions
# ---------------------------------------------------------------------------


async def subscribe_podcast(user_id: str, podcast: Podcast) -> bool:
    try:
        db = get_client()
        db.table("podcast_subscriptions").upsert(
            {
                "user_id": user_id,
                "rss_url": podcast.rss_url,
                "title": podcast.title,
                "author": podcast.author,
                "thumbnail_url": podcast.thumbnail_url,
                "description": podcast.description,
            },
            on_conflict="user_id,rss_url",
        ).execute()
        return True
    except Exception as exc:
        logger.error("subscribe_podcast failed: %s", exc)
        return False


async def unsubscribe_podcast(user_id: str, rss_url: str) -> bool:
    try:
        db = get_client()
        db.table("podcast_subscriptions").delete().eq("user_id", user_id).eq("rss_url", rss_url).execute()
        return True
    except Exception as exc:
        logger.error("unsubscribe_podcast failed: %s", exc)
        return False


async def get_podcast_subscriptions(user_id: str) -> list[Podcast]:
    try:
        db = get_client()
        response = (
            db.table("podcast_subscriptions")
            .select("*")
            .eq("user_id", user_id)
            .order("created_at", desc=True)
            .execute()
        )
        podcasts = []
        for row in (response.data or []):
            try:
                podcasts.append(
                    Podcast(
                        rss_url=row["rss_url"],
                        title=row["title"],
                        author=row["author"],
                        thumbnail_url=row.get("thumbnail_url"),
                        description=row.get("description"),
                    )
                )
            except Exception:
                pass
        return podcasts
    except Exception as exc:
        logger.error("get_podcast_subscriptions failed: %s", exc)
        return []


# ---------------------------------------------------------------------------
# Episode Progress
# ---------------------------------------------------------------------------


async def upsert_episode_progress(
    user_id: str,
    episode_guid: str,
    rss_url: str,
    position: int,
    completed: bool,
) -> bool:
    try:
        db = get_client()
        db.table("episode_progress").upsert(
            {
                "user_id": user_id,
                "episode_guid": episode_guid,
                "rss_url": rss_url,
                "position": position,
                "completed": completed,
                "updated_at": datetime.now(timezone.utc).isoformat(),
            },
            on_conflict="user_id,episode_guid",
        ).execute()
        return True
    except Exception as exc:
        logger.error("upsert_episode_progress failed: %s", exc)
        return False


async def get_episode_progress(
    user_id: str, episode_guid: str
) -> Optional[dict[str, Any]]:
    try:
        db = get_client()
        response = (
            db.table("episode_progress")
            .select("*")
            .eq("user_id", user_id)
            .eq("episode_guid", episode_guid)
            .single()
            .execute()
        )
        return response.data
    except Exception as exc:
        logger.debug("get_episode_progress failed: %s", exc)
        return None
