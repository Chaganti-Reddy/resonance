"""
Artist suggestion endpoint using iTunes Search API.
No API key required. Returns mainstream artist names with artwork.
Results cached in Redis for 1 hour.
"""
import logging
from typing import Optional

import httpx
from fastapi import APIRouter, Query

from app.services import cache_service

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api", tags=["artists"])

ITUNES_SEARCH = "https://itunes.apple.com/search"
_TTL = 3600


async def _fetch_from_itunes(
    genres: list[str],
    country: str | None,
    total: int,
) -> list[dict]:
    seen: set[str] = set()
    artists: list[dict] = []

    async with httpx.AsyncClient(timeout=10.0) as client:
        for genre in genres:
            if len(artists) >= total:
                break
            try:
                params: dict = {
                    "term": genre,
                    "entity": "musicTrack",
                    "media": "music",
                    "limit": "50",
                    "lang": "en_us",
                }
                if country:
                    params["country"] = country

                resp = await client.get(ITUNES_SEARCH, params=params)
                resp.raise_for_status()
                results = resp.json().get("results", [])

                for r in results:
                    name = (r.get("artistName") or "").strip()
                    image = (
                        r.get("artworkUrl100")
                        or r.get("artworkUrl60")
                        or ""
                    )
                    skip = (
                        not name
                        or name.lower() in ("various artists", "unknown artist")
                        or name in seen
                    )
                    if not skip:
                        seen.add(name)
                        artists.append({"name": name, "image_url": image})
            except Exception as exc:
                logger.warning("iTunes search failed for '%s': %s", genre, exc)

    return artists


@router.get("/artists/suggest")
async def suggest_artists(
    genres: str = Query(default="pop,rock,hip-hop,r&b,electronic"),
    country: Optional[str] = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
) -> list[dict]:
    """
    Suggest mainstream artists via iTunes Search API.
    Returns [{name, image_url}] filtered by country when provided.
    """
    genre_list = [g.strip() for g in genres.split(",") if g.strip()]
    if not genre_list:
        genre_list = ["pop", "rock", "hip-hop"]

    # Cache a large fixed-size batch by genre+country only.
    # Any offset/limit combo slices from the same cached list — no cache miss on load-more.
    _MAX_FETCH = 200
    cache_key = f"artists:suggest:{','.join(sorted(genre_list))}:{country or ''}"

    cached = await cache_service.get_json(cache_key)
    if cached is None:
        cached = await _fetch_from_itunes(genre_list, country, _MAX_FETCH)
        await cache_service.set_json(cache_key, cached, ttl_seconds=_TTL)

    return cached[offset : offset + limit]
