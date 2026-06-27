import asyncio
import logging
import os
import uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

from app.config import get_settings
from app.models.song import Song

logger = logging.getLogger(__name__)

_executor = ThreadPoolExecutor(max_workers=2, thread_name_prefix="local_scan")

SUPPORTED_EXTENSIONS = {".mp3", ".flac", ".ogg", ".m4a", ".wav", ".aac", ".wma", ".opus"}


def _read_tags(file_path: Path) -> dict[str, Any]:
    """Read ID3/audio metadata tags from a file using mutagen."""
    tags: dict[str, Any] = {
        "title": file_path.stem,
        "artist": "Unknown Artist",
        "album": None,
        "duration": 0,
    }
    try:
        from mutagen import File as MutagenFile  # type: ignore

        audio = MutagenFile(str(file_path), easy=True)
        if audio is None:
            return tags

        def _get_tag(key: str) -> str | None:
            val = audio.get(key)
            if val and len(val) > 0:
                return str(val[0])
            return None

        title = _get_tag("title")
        if title:
            tags["title"] = title

        artist = _get_tag("artist") or _get_tag("albumartist")
        if artist:
            tags["artist"] = artist

        album = _get_tag("album")
        if album:
            tags["album"] = album

        if hasattr(audio, "info") and audio.info:
            tags["duration"] = int(getattr(audio.info, "length", 0))

    except Exception as exc:
        logger.debug("mutagen failed for %s: %s", file_path, exc)

    return tags


def _extract_artwork_bytes(file_path: Path) -> bytes | None:
    """Extract embedded cover art from an audio file using mutagen."""
    try:
        from mutagen import File as MutagenFile  # type: ignore

        audio = MutagenFile(str(file_path))
        if audio is None:
            return None

        # ID3 (MP3, AIFF) — APIC frames
        if audio.tags:
            for key in list(audio.tags.keys()):
                if key.startswith("APIC"):
                    return audio.tags[key].data  # type: ignore[attr-defined]

        # MP4 / M4A / AAC — covr atom
        if audio.tags and hasattr(audio.tags, "get"):
            covr = audio.tags.get("covr")  # type: ignore[union-attr]
            if covr:
                return bytes(covr[0])

        # FLAC — picture blocks
        if hasattr(audio, "pictures") and audio.pictures:
            return audio.pictures[0].data  # type: ignore[attr-defined]

        # OGG Vorbis — METADATA_BLOCK_PICTURE (base64-encoded FLAC picture)
        if audio.tags and hasattr(audio.tags, "get"):
            pics = audio.tags.get("metadata_block_picture", [])  # type: ignore[union-attr]
            if pics:
                import base64
                from mutagen.flac import Picture  # type: ignore
                pic = Picture(base64.b64decode(pics[0]))
                return pic.data

    except Exception as exc:
        logger.debug("Artwork extraction failed for %s: %s", file_path, exc)
    return None


def get_artwork_bytes(file_path: Path) -> bytes | None:
    """Public wrapper for artwork extraction (called from router)."""
    return _extract_artwork_bytes(file_path)


def _sync_scan_directory(music_path: str, query: str, limit: int) -> list[Song]:
    """Scan LOCAL_MUSIC_PATH for audio files matching the query."""
    root = Path(music_path)
    if not root.exists() or not root.is_dir():
        return []

    query_lower = query.lower()
    songs: list[Song] = []

    for dirpath, _dirs, files in os.walk(root):
        for filename in files:
            file_path = Path(dirpath) / filename
            if file_path.suffix.lower() not in SUPPORTED_EXTENSIONS:
                continue

            tags = _read_tags(file_path)

            # Match against filename, title, and artist
            searchable = " ".join(
                filter(
                    None,
                    [
                        filename.lower(),
                        tags.get("title", "").lower(),
                        tags.get("artist", "").lower(),
                        (tags.get("album") or "").lower(),
                    ],
                )
            )

            if query_lower not in searchable:
                continue

            # Use relative path as external_id (URL-safe)
            rel_path = str(file_path.relative_to(root))
            external_id = rel_path.replace("\\", "/")

            songs.append(
                Song(
                    id=str(uuid.uuid4()),
                    external_id=external_id,
                    source="local",
                    title=tags["title"],
                    artist=tags["artist"],
                    album=tags.get("album"),
                    duration=tags["duration"],
                    # Relative URL — Flutter prepends baseUrl
                    thumbnail_url=f"/api/local/artwork/{external_id}",
                )
            )

            if len(songs) >= limit:
                break

        if len(songs) >= limit:
            break

    return songs[:limit]


async def search(query: str, limit: int = 20, music_path: str | None = None) -> list[Song]:
    """
    Search local music directory for files matching the query.

    Matches against filename, title, artist, and album ID3 tags.
    Handles missing directory gracefully (returns empty list).
    """
    settings = get_settings()
    music_path_to_use = music_path or settings.local_music_path

    if not os.path.isdir(music_path_to_use):
        logger.debug("LOCAL_MUSIC_PATH '%s' does not exist or is not a directory", music_path_to_use)
        return []

    try:
        loop = asyncio.get_event_loop()
        songs = await loop.run_in_executor(
            _executor, _sync_scan_directory, music_path_to_use, query, limit
        )
        return songs
    except Exception as exc:
        logger.error("Local music search failed: %s", exc)
        return []


async def get_stream_url(file_path: str) -> str:
    """
    Return a URL for streaming a local file.

    The file_path is the relative path under LOCAL_MUSIC_PATH.
    Returns a /api/local/file/{path} endpoint URL that the
    local file serving router handles.
    """
    # Sanitise path to prevent directory traversal
    safe_path = file_path.lstrip("/").replace("..", "")
    return f"/api/local/file/{safe_path}"


def resolve_local_path(file_path: str) -> Path | None:
    """
    Resolve a relative file_path to an absolute Path under LOCAL_MUSIC_PATH.

    Returns None if the file does not exist or if path traversal is detected.
    """
    settings = get_settings()
    root = Path(settings.local_music_path).resolve()
    try:
        target = (root / file_path).resolve()
        # Guard against path traversal
        target.relative_to(root)
        if target.exists() and target.is_file():
            return target
        return None
    except (ValueError, OSError):
        return None
