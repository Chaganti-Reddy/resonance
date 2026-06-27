"""Radio/mix generation — returns related songs for a seed track."""
import logging

from app.models.song import Song
from app.services import cache_service, invidious_service, music_orchestrator  # type: ignore[attr-defined]

logger = logging.getLogger(__name__)

RADIO_TTL = 2 * 3600  # 2 hours


async def get_radio(external_id: str, source: str, limit: int = 20) -> list[Song]:
    """
    Generate a radio mix of related songs for a seed track.
    For YouTube: uses Invidious recommendedVideos.
    For other sources: falls back to a title-based search.
    """
    cache_key = f"radio:{source}:{external_id}:{limit}"
    cached = await cache_service.get_json(cache_key)
    if cached is not None:
        try:
            return [Song(**d) for d in cached]
        except Exception:
            pass

    songs: list[Song] = []

    if source == "youtube":
        songs = await invidious_service.get_related(external_id, limit + 1)
        songs = [s for s in songs if s.external_id != external_id]

    if not songs:
        # Fallback: search by seed track info
        try:
            seed = await invidious_service.search(external_id, 1)
            if seed:
                query = f"{seed[0].artist} {seed[0].title}"
                results = await music_orchestrator.search(query, limit=limit + 1)
                songs = [s for s in results if s.external_id != external_id]
        except Exception as exc:
            logger.warning("Radio fallback search failed for %s: %s", external_id, exc)

    songs = songs[:limit]

    if songs:
        await cache_service.set_json(
            cache_key, [s.model_dump() for s in songs], ttl_seconds=RADIO_TTL
        )
    return songs
