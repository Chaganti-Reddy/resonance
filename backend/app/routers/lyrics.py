from fastapi import APIRouter, HTTPException, Query

from app.models.song import LyricsResult
from app.services import lyrics_service

router = APIRouter(prefix="/api", tags=["lyrics"])


@router.get("/lyrics", response_model=LyricsResult)
async def get_lyrics(
    title: str = Query(..., min_length=1, description="Song title"),
    artist: str = Query(..., min_length=1, description="Artist name"),
) -> LyricsResult:
    """
    Retrieve synced or plain-text lyrics for a track.

    Uses LRCLIB as the lyrics provider. Synced lyrics include per-line timestamps
    in seconds for karaoke-style display. Results cached 24 hours.
    """
    result = await lyrics_service.get_lyrics(title=title, artist=artist)
    if result is None:
        raise HTTPException(
            status_code=404,
            detail=f"Lyrics not found for '{title}' by '{artist}'",
        )
    return result
