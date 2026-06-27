import asyncio
import logging
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from typing import Optional

import feedparser  # type: ignore
import httpx

from app.models.podcast import Podcast, PodcastEpisode
from app.services import cache_service

logger = logging.getLogger(__name__)

EPISODES_TTL = 30 * 60      # 30 minutes
PODCAST_SEARCH_TTL = 3600   # 1 hour

ITUNES_SEARCH_URL = "https://itunes.apple.com/search"


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _parse_duration_str(duration_str: str) -> int:
    """
    Convert an iTunes/RSS duration string to integer seconds.

    Handles formats: "HH:MM:SS", "MM:SS", plain seconds as string.
    """
    if not duration_str:
        return 0
    duration_str = duration_str.strip()
    try:
        parts = duration_str.split(":")
        if len(parts) == 3:
            return int(parts[0]) * 3600 + int(parts[1]) * 60 + int(parts[2])
        elif len(parts) == 2:
            return int(parts[0]) * 60 + int(parts[1])
        else:
            return int(float(duration_str))
    except (ValueError, IndexError):
        return 0


def _parse_pub_date(date_str: str) -> datetime:
    """Parse an RSS pubDate string to a timezone-aware datetime."""
    if not date_str:
        return datetime.now(timezone.utc)
    try:
        return parsedate_to_datetime(date_str)
    except Exception:
        return datetime.now(timezone.utc)


def _itunes_result_to_podcast(result: dict) -> Optional[Podcast]:
    """Convert an iTunes search result dict to a Podcast model."""
    try:
        rss_url = result.get("feedUrl")
        if not rss_url:
            return None
        return Podcast(
            rss_url=rss_url,
            title=result.get("collectionName") or result.get("trackName") or "Unknown Podcast",
            author=result.get("artistName") or "Unknown Author",
            thumbnail_url=result.get("artworkUrl600") or result.get("artworkUrl100"),
            description=None,  # iTunes search doesn't return description
        )
    except Exception as exc:
        logger.debug("Failed to convert iTunes result to Podcast: %s", exc)
        return None


def _feedparser_entry_to_episode(entry: dict, rss_url: str, index: int) -> Optional[PodcastEpisode]:
    """Convert a feedparser entry to a PodcastEpisode model."""
    try:
        guid = entry.get("id") or entry.get("guid") or f"{rss_url}:{index}"

        # Find audio enclosure
        audio_url = ""
        enclosures = entry.get("enclosures") or []
        for enc in enclosures:
            mime = enc.get("type", "")
            if "audio" in mime or enc.get("href", "").endswith((".mp3", ".m4a", ".ogg", ".aac")):
                audio_url = enc.get("href") or enc.get("url", "")
                break
        if not audio_url:
            # Some feeds put the URL in links
            links = entry.get("links") or []
            for link in links:
                if "audio" in link.get("type", "") or link.get("rel") == "enclosure":
                    audio_url = link.get("href", "")
                    break

        if not audio_url:
            return None

        title = entry.get("title") or "Unknown Episode"
        description = entry.get("summary") or entry.get("description")

        # Duration
        itunes_duration = (entry.get("itunes_duration") or "").strip()
        duration = _parse_duration_str(itunes_duration)

        pub_date_str = entry.get("published") or entry.get("updated") or ""
        pub_date = _parse_pub_date(pub_date_str)

        return PodcastEpisode(
            guid=guid,
            podcast_rss_url=rss_url,
            title=title,
            description=description,
            audio_url=audio_url,
            duration=duration,
            pub_date=pub_date,
        )
    except Exception as exc:
        logger.debug("Failed to convert feedparser entry to PodcastEpisode: %s", exc)
        return None


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------


async def search_podcasts(query: str) -> list[Podcast]:
    """
    Search for podcasts using the iTunes Search API.
    """
    cache_key = f"podcast_search:{query.lower()}"
    cached = await cache_service.get_json(cache_key)
    if cached is not None:
        try:
            return [Podcast(**d) for d in cached]
        except Exception:
            pass

    params = {
        "media": "podcast",
        "term": query,
        "limit": 20,
    }

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(ITUNES_SEARCH_URL, params=params)
            response.raise_for_status()
            data = response.json()

        results = data.get("results") or []
        podcasts = []
        for result in results:
            podcast = _itunes_result_to_podcast(result)
            if podcast:
                podcasts.append(podcast)

        await cache_service.set_json(
            cache_key,
            [p.model_dump() for p in podcasts],
            ttl_seconds=PODCAST_SEARCH_TTL,
        )
        return podcasts

    except httpx.HTTPStatusError as exc:
        logger.warning("iTunes podcast search HTTP error: %s", exc)
        return []
    except Exception as exc:
        logger.error("Podcast search failed: %s", exc)
        return []


async def get_episodes(rss_url: str) -> list[PodcastEpisode]:
    """
    Fetch and parse episodes from a podcast RSS feed.

    Uses feedparser in a thread pool (it is synchronous).
    Results are cached for 30 minutes.
    """
    cache_key = f"podcast_episodes:{rss_url}"
    cached = await cache_service.get_json(cache_key)
    if cached is not None:
        try:
            return [PodcastEpisode(**d) for d in cached]
        except Exception:
            pass

    def _sync_parse(url: str) -> feedparser.FeedParserDict:
        return feedparser.parse(url)

    try:
        loop = asyncio.get_event_loop()
        feed = await loop.run_in_executor(None, _sync_parse, rss_url)
    except Exception as exc:
        logger.error("feedparser failed for %s: %s", rss_url, exc)
        return []

    entries = feed.get("entries") or []
    episodes: list[PodcastEpisode] = []
    for i, entry in enumerate(entries):
        episode = _feedparser_entry_to_episode(entry, rss_url, i)
        if episode:
            episodes.append(episode)

    await cache_service.set_json(
        cache_key,
        [e.model_dump() for e in episodes],
        ttl_seconds=EPISODES_TTL,
    )
    return episodes
