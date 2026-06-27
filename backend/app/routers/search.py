from typing import Optional

from fastapi import APIRouter, Query

from app.models.song import Song
from app.services import invidious_service, music_orchestrator  # type: ignore[attr-defined]

router = APIRouter(prefix="/api", tags=["search"])


@router.get("/search", response_model=list[Song])
async def search_songs(
    q: str = Query(..., min_length=1),
    source: str = Query(default="all", description="all | youtube | local"),
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    local_path: Optional[str] = Query(default=None),
) -> list[Song]:
    """Search for songs. Results cached in Redis for 1 hour."""
    return await music_orchestrator.search(
        query=q, source=source, limit=limit, offset=offset, local_path=local_path
    )


@router.get("/search/suggestions", response_model=list[str])
async def search_suggestions(
    q: str = Query(..., min_length=1),
) -> list[str]:
    """YouTube search autocomplete suggestions via Invidious."""
    return await invidious_service.get_suggestions(q)
