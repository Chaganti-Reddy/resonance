"""
Invidious-based YouTube music service.
Replaces yt-dlp: stream URL resolution in ~150ms vs 3-5s.
Multiple public instances with automatic fallback for reliability.
"""
import logging
import uuid
from typing import Any

import httpx

from app.models.song import Song

logger = logging.getLogger(__name__)

# Public Invidious instances — tried in order, first success wins.
# Sources: https://api.invidious.io (health-checked instances)
_INSTANCES = [
    "https://inv.riverside.rocks",
    "https://invidious.kavin.rocks",
    "https://yt.artemislena.eu",
    "https://invidious.privacydev.net",
    "https://invidious.nerdvpn.de",
    "https://vid.puffyan.us",
    "https://invidious.slipfox.xyz",
]

_TIMEOUT = httpx.Timeout(10.0, connect=5.0)


async def _get(path: str, params: dict | None = None) -> Any:
    """Try each Invidious instance in order; return first successful JSON response."""
    async with httpx.AsyncClient(timeout=_TIMEOUT) as client:
        for instance in _INSTANCES:
            try:
                r = await client.get(f"{instance}{path}", params=params or {})
                if r.status_code == 200:
                    return r.json()
                logger.debug("Invidious %s returned %d for %s", instance, r.status_code, path)
            except Exception as exc:
                logger.debug("Invidious instance %s failed: %s", instance, exc)
    raise RuntimeError(f"All Invidious instances failed for {path}")


def _best_thumbnail(video_id: str, thumbnails: list[dict]) -> str:
    """Pick highest-quality thumbnail; fallback to YouTube CDN directly."""
    preferred = ["maxresdefault", "sddefault", "hqdefault", "high", "medium", "default"]
    for quality in preferred:
        for t in thumbnails:
            if t.get("quality") == quality and t.get("url"):
                return t["url"]
    return f"https://i.ytimg.com/vi/{video_id}/hqdefault.jpg"


def _parse_bitrate(f: dict) -> int:
    try:
        return int(f.get("bitrate", 0))
    except (ValueError, TypeError):
        return 0


def _entry_to_song(entry: dict) -> Song | None:
    """Convert an Invidious search result entry to a Song."""
    try:
        video_id = entry.get("videoId") or ""
        if not video_id:
            return None
        duration = int(entry.get("lengthSeconds") or 0)
        if duration == 0:
            return None  # skip live streams
        return Song(
            id=str(uuid.uuid4()),
            external_id=video_id,
            source="youtube",
            title=entry.get("title") or "Unknown Title",
            artist=entry.get("author") or "Unknown Artist",
            duration=duration,
            thumbnail_url=_best_thumbnail(video_id, entry.get("videoThumbnails") or []),
        )
    except Exception as exc:
        logger.debug("Failed to convert Invidious entry: %s", exc)
        return None


async def search(query: str, limit: int = 20, offset: int = 0) -> list[Song]:
    """Search YouTube via Invidious. Returns Song objects with real thumbnails."""
    try:
        page = (offset // 20) + 1
        data = await _get("/api/v1/search", {
            "q": query,
            "type": "video",
            "page": page,
            "fields": "videoId,title,author,lengthSeconds,videoThumbnails",
        })
        if not isinstance(data, list):
            return []
        songs = []
        for entry in data:
            song = _entry_to_song(entry)
            if song:
                songs.append(song)
        page_offset = offset % 20
        return songs[page_offset: page_offset + limit]
    except Exception as exc:
        logger.error("Invidious search failed for '%s': %s", query, exc)
        return []


async def get_stream_url(video_id: str, quality: str = "high") -> str:
    """
    Get direct audio CDN URL via Invidious (~150ms).
    Returns a URL pointing at YouTube's CDN — never proxied.
    Raises ValueError if no stream URL found.
    """
    data = await _get(
        f"/api/v1/videos/{video_id}",
        {"fields": "adaptiveFormats,formatStreams"},
    )

    # Prefer audio-only adaptive formats (opus/webm or aac/mp4)
    adaptive = [
        f for f in (data.get("adaptiveFormats") or [])
        if f.get("type", "").startswith("audio/") and f.get("url")
    ]
    if adaptive:
        adaptive.sort(key=_parse_bitrate, reverse=True)
        if quality == "low":
            return adaptive[-1]["url"]
        elif quality == "medium" and len(adaptive) > 1:
            return adaptive[len(adaptive) // 2]["url"]
        return adaptive[0]["url"]

    # Fallback: combined video+audio stream (audio still plays fine)
    formats = data.get("formatStreams") or []
    if formats:
        return formats[-1]["url"]

    raise ValueError(f"No stream URL found for video {video_id}")


async def get_related(video_id: str, limit: int = 20) -> list[Song]:
    """Return recommended videos for a seed track (used by radio feature)."""
    try:
        data = await _get(
            f"/api/v1/videos/{video_id}",
            {"fields": "recommendedVideos"},
        )
        songs = []
        for entry in (data.get("recommendedVideos") or []):
            vid = entry.get("videoId") or ""
            if not vid or vid == video_id:
                continue
            duration = int(entry.get("lengthSeconds") or 0)
            if duration == 0:
                continue
            songs.append(Song(
                id=str(uuid.uuid4()),
                external_id=vid,
                source="youtube",
                title=entry.get("title") or "Unknown Title",
                artist=entry.get("author") or "Unknown Artist",
                duration=duration,
                thumbnail_url=_best_thumbnail(vid, entry.get("videoThumbnails") or []),
            ))
        return songs[:limit]
    except Exception as exc:
        logger.error("Invidious get_related failed for %s: %s", video_id, exc)
        return []


async def get_suggestions(query: str) -> list[str]:
    """Search autocomplete suggestions from YouTube via Invidious."""
    try:
        data = await _get("/api/v1/search/suggestions", {"q": query})
        return data.get("suggestions") or []
    except Exception as exc:
        logger.debug("Invidious suggestions failed: %s", exc)
        return []
