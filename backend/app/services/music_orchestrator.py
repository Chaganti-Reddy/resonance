"""
Music orchestrator — single source: Invidious (YouTube).
Optional local file search when local_path is provided.
Stream URLs cached in Redis for 6 hours.
"""
import logging
from datetime import datetime, timedelta, timezone

from app.models.song import Song, StreamResponse
from app.services import (  # type: ignore[attr-defined]
    cache_service,
    invidious_service,
    local_service,
)

logger = logging.getLogger(__name__)

STREAM_URL_TTL = 6 * 3600  # YouTube CDN URLs valid ~6h
SEARCH_TTL = 3600           # Search results cached 1h


def _songs_to_dicts(songs: list[Song]) -> list[dict]:
    return [s.model_dump() for s in songs]


def _dicts_to_songs(data: list[dict]) -> list[Song]:
    return [Song(**d) for d in data]


async def search(
    query: str,
    source: str = "all",
    limit: int = 20,
    offset: int = 0,
    local_path: str | None = None,
    fast: bool = False,  # noqa: ARG001 — kept for backwards compat
) -> list[Song]:
    """Search YouTube via Invidious. Results cached in Redis for 1 hour."""
    cache_key = f"search:{query}:{limit}:{offset}:{local_path or ''}"
    cached = await cache_service.get_json(cache_key)
    if cached is not None:
        try:
            return _dicts_to_songs(cached)
        except Exception:
            pass

    if source == "local":
        songs = await local_service.search(query, limit, music_path=local_path)
    else:
        songs = await invidious_service.search(query, limit, offset)
        # Append local files if a path is configured and we still have room
        if local_path and len(songs) < limit:
            local_songs = await local_service.search(
                query, limit - len(songs), music_path=local_path
            )
            songs = [*songs, *local_songs]

    songs = songs[:limit]
    await cache_service.set_json(cache_key, _songs_to_dicts(songs), ttl_seconds=SEARCH_TTL)
    return songs


async def get_stream_url(
    external_id: str, source: str, quality: str = "high"
) -> StreamResponse:
    """
    Get direct CDN stream URL for a track. Cached in Redis for 6 hours.
    Local files are served directly; everything else goes through Invidious.
    """
    cache_key = f"stream:{source}:{external_id}:{quality}"
    cached = await cache_service.get_json(cache_key)
    if cached is not None:
        try:
            return StreamResponse(**cached)
        except Exception:
            pass

    if source == "local":
        stream_url = await local_service.get_stream_url(external_id)
        actual_source = "local"
    else:
        stream_url = await invidious_service.get_stream_url(external_id, quality)
        actual_source = "youtube"

    expires_at = datetime.now(timezone.utc) + timedelta(seconds=STREAM_URL_TTL)
    response = StreamResponse(
        stream_url=stream_url,
        external_id=external_id,
        source=actual_source,
        quality=quality,
        expires_at=expires_at,
    )
    await cache_service.set_json(
        cache_key, response.model_dump(), ttl_seconds=STREAM_URL_TTL
    )
    return response
