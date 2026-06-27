from typing import Optional

from fastapi import APIRouter, Depends, Query

from app.middleware.auth import get_current_user
from app.models.song import Song
from app.models.user import UserProfile
from app.services import music_orchestrator, recommendations_service, supabase_service

router = APIRouter(prefix="/api", tags=["recommendations"])


@router.get("/recommendations/trending", response_model=list[Song])
async def get_trending(
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    country: Optional[str] = Query(default=None),
    artists: Optional[str] = Query(default=None),
) -> list[Song]:
    """Return globally trending songs (no auth required)."""
    try:
        artist_list = [a.strip() for a in artists.split(",") if a.strip()] if artists else []
        country_suffix = f" {country} chart hits" if country else ""
        if artist_list:
            query = f"{artist_list[0]} trending{country_suffix}"
        else:
            query = f"trending music hits chart topper{country_suffix}"
        results = await music_orchestrator.search(query, limit=limit + offset, fast=True)
        return results[offset:offset + limit]
    except Exception:
        return []


@router.get("/recommendations/new-releases", response_model=list[Song])
async def get_new_releases(
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    country: Optional[str] = Query(default=None),
    artists: Optional[str] = Query(default=None),
) -> list[Song]:
    """Return new music releases (no auth required)."""
    try:
        artist_list = [a.strip() for a in artists.split(",") if a.strip()] if artists else []
        country_suffix = f" {country}" if country else ""
        if artist_list:
            query = f"{artist_list[0]} new release 2025{country_suffix}"
        else:
            query = f"new music releases 2025{country_suffix}"
        results = await music_orchestrator.search(query, limit=limit + offset, fast=True)
        return results[offset:offset + limit]
    except Exception:
        return []


@router.get("/recommendations", response_model=list[Song])
async def get_recommendations(
    limit: int = Query(default=20, ge=1, le=100, description="Number of recommendations"),
    offset: int = Query(default=0, ge=0, description="Skip first N results for phase-2 fetch"),
    country: Optional[str] = Query(default=None, description="ISO country code for regional bias"),
    artists: Optional[str] = Query(default=None, description="Comma-separated artist hints"),
    current_user: UserProfile = Depends(get_current_user),
) -> list[Song]:
    """
    Get personalised song recommendations for the authenticated user.

    Based on listening history, liked songs, and optional country/artist hints.
    Requires authentication.
    """
    db = supabase_service.get_client()
    artist_hints = [a.strip() for a in artists.split(",") if a.strip()] if artists else []
    return await recommendations_service.get_recommendations(
        user_id=current_user.id,
        supabase_client=db,
        limit=limit,
        offset=offset,
        country=country,
        artist_hints=artist_hints,
    )
