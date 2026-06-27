from fastapi import APIRouter, Query

from app.models.song import Song
from app.services import radio_service

router = APIRouter(prefix="/api", tags=["radio"])


@router.get("/radio", response_model=list[Song])
async def get_radio(
    external_id: str = Query(..., description="Seed track external ID"),
    source: str = Query(default="youtube", description="Source of seed track"),
    limit: int = Query(default=20, ge=1, le=50, description="Number of related tracks"),
) -> list[Song]:
    """
    Generate a radio/mix of related songs based on a seed track.

    For YouTube seeds, uses yt-dlp related video data.
    Results are cached for 2 hours.
    """
    return await radio_service.get_radio(
        external_id=external_id,
        source=source,
        limit=limit,
    )
