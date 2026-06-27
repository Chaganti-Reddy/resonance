import logging
import re
from typing import Optional

import httpx

from app.models.song import LyricsLine, LyricsResult  # noqa: F401 (re-exported from models)
from app.services import cache_service

logger = logging.getLogger(__name__)

LRCLIB_BASE = "https://lrclib.net/api"
LYRICS_TTL = 24 * 3600  # 24 hours


# ---------------------------------------------------------------------------
# LRC parser
# ---------------------------------------------------------------------------


def _parse_lrc(lrc_text: str) -> list[LyricsLine]:
    """
    Parse an LRC format string into a list of LyricsLine objects.

    LRC format:  [mm:ss.xx] lyric text
    """
    lines: list[LyricsLine] = []
    pattern = re.compile(r"\[(\d{1,2}):(\d{2})\.(\d{1,3})\](.*)")

    for raw_line in lrc_text.splitlines():
        raw_line = raw_line.strip()
        match = pattern.match(raw_line)
        if not match:
            continue
        minutes = int(match.group(1))
        seconds = int(match.group(2))
        centiseconds_str = match.group(3)
        # Normalise to 2 decimal places worth of fractional seconds
        frac = int(centiseconds_str) / (10 ** len(centiseconds_str))
        time_sec = minutes * 60 + seconds + frac
        text = match.group(4).strip()
        if text:  # skip blank-text timing lines
            lines.append(LyricsLine(time=round(time_sec, 2), text=text))

    lines.sort(key=lambda l: l.time)
    return lines


def _best_match(results: list[dict], title: str, artist: str) -> dict | None:
    """
    Pick the best matching result from lrclib by comparing title and artist
    using a simple case-insensitive substring strategy.
    """
    if not results:
        return None

    title_lower = title.lower()
    artist_lower = artist.lower()

    # Prefer results where both title and artist match
    for result in results:
        r_title = (result.get("trackName") or "").lower()
        r_artist = (result.get("artistName") or "").lower()
        if title_lower in r_title and artist_lower in r_artist:
            return result

    # Fall back to title match only
    for result in results:
        r_title = (result.get("trackName") or "").lower()
        if title_lower in r_title:
            return result

    # Use first result
    return results[0]


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------


async def get_lyrics(title: str, artist: str) -> Optional[LyricsResult]:
    """
    Fetch lyrics for a track from LRCLIB.

    Returns a LyricsResult with synced lines (if available) or plain text,
    or None if no lyrics are found.
    """
    cache_key = f"lyrics:{title.lower()}:{artist.lower()}"
    cached = await cache_service.get_json(cache_key)
    if cached is not None:
        try:
            return LyricsResult(**cached)
        except Exception:
            pass

    query = f"{title} {artist}".strip()
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                f"{LRCLIB_BASE}/search",
                params={"q": query},
            )
            response.raise_for_status()
            results = response.json()
    except httpx.HTTPStatusError as exc:
        logger.warning("LRCLIB HTTP error for '%s': %s", query, exc)
        return None
    except Exception as exc:
        logger.error("LRCLIB request failed for '%s': %s", query, exc)
        return None

    if not results:
        return None

    best = _best_match(results, title, artist)
    if best is None:
        return None

    synced_lyrics: str | None = best.get("syncedLyrics")
    plain_lyrics: str | None = best.get("plainLyrics")

    if synced_lyrics:
        lines = _parse_lrc(synced_lyrics)
        result = LyricsResult(synced=True, lines=lines, plain_text=plain_lyrics)
    elif plain_lyrics:
        # Build minimal LyricsLine list from plain text (no timing)
        plain_lines = [
            LyricsLine(time=0.0, text=line)
            for line in plain_lyrics.splitlines()
            if line.strip()
        ]
        result = LyricsResult(synced=False, lines=plain_lines, plain_text=plain_lyrics)
    else:
        return None

    await cache_service.set_json(cache_key, result.model_dump(), ttl_seconds=LYRICS_TTL)
    return result
