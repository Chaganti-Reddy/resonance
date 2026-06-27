import logging

from fastapi import APIRouter, Depends
from pydantic import BaseModel

from app.middleware.auth import get_current_user
from app.models.user import UserProfile
from app.services import preferences_service

router = APIRouter(prefix="/api/preferences", tags=["preferences"])
logger = logging.getLogger(__name__)


class Preferences(BaseModel):
    liked_genres: list[str] = []
    liked_artists: list[str] = []
    onboarding_done: bool = False


@router.get("", response_model=Preferences)
async def get_user_preferences(
    current_user: UserProfile = Depends(get_current_user),
) -> Preferences:
    """Return the authenticated user's genre/artist preferences."""
    prefs = await preferences_service.get_preferences(current_user.id)
    return Preferences(
        liked_genres=prefs.get("liked_genres") or [],
        liked_artists=prefs.get("liked_artists") or [],
        onboarding_done=bool(prefs.get("onboarding_done", False)),
    )


@router.post("", response_model=Preferences)
async def save_user_preferences(
    body: Preferences,
    current_user: UserProfile = Depends(get_current_user),
) -> Preferences:
    """Save / overwrite the authenticated user's preferences."""
    await preferences_service.save_preferences(
        current_user.id,
        {
            "liked_genres": body.liked_genres,
            "liked_artists": body.liked_artists,
            "onboarding_done": body.onboarding_done,
        },
    )
    return body
