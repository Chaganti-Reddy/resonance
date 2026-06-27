from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel

from app.middleware.auth import get_current_user
from app.models.podcast import Podcast, PodcastEpisode, ProgressUpdate
from app.models.user import UserProfile
from app.services import podcast_service, supabase_service

router = APIRouter(prefix="/api/podcasts", tags=["podcasts"])


class SubscribeRequest(BaseModel):
    podcast: Podcast


# ---------------------------------------------------------------------------
# Discovery
# ---------------------------------------------------------------------------


@router.get("/search", response_model=list[Podcast])
async def search_podcasts(
    q: str = Query(..., min_length=1, description="Search query"),
) -> list[Podcast]:
    """Search for podcasts via the iTunes Search API."""
    return await podcast_service.search_podcasts(query=q)


@router.get("/episodes", response_model=list[PodcastEpisode])
async def get_episodes(
    rss_url: str = Query(..., description="Podcast RSS feed URL"),
) -> list[PodcastEpisode]:
    """
    Fetch episodes for a podcast by RSS URL.

    Parses the RSS feed and returns all episodes with audio URLs.
    Results cached 30 minutes.
    """
    episodes = await podcast_service.get_episodes(rss_url=rss_url)
    if not episodes:
        raise HTTPException(
            status_code=404,
            detail=f"No episodes found for RSS URL: {rss_url}",
        )
    return episodes


# ---------------------------------------------------------------------------
# Subscriptions (auth required)
# ---------------------------------------------------------------------------


@router.post("/subscribe", status_code=status.HTTP_201_CREATED)
async def subscribe(
    body: SubscribeRequest,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """Subscribe to a podcast."""
    success = await supabase_service.subscribe_podcast(current_user.id, body.podcast)
    if not success:
        raise HTTPException(status_code=500, detail="Failed to subscribe to podcast")
    return {"status": "subscribed", "rss_url": body.podcast.rss_url}


@router.delete("/subscribe", status_code=status.HTTP_204_NO_CONTENT)
async def unsubscribe(
    rss_url: str = Query(..., description="Podcast RSS feed URL to unsubscribe from"),
    current_user: UserProfile = Depends(get_current_user),
) -> None:
    """Unsubscribe from a podcast."""
    await supabase_service.unsubscribe_podcast(current_user.id, rss_url)


@router.get("/subscriptions", response_model=list[Podcast])
async def get_subscriptions(
    current_user: UserProfile = Depends(get_current_user),
) -> list[Podcast]:
    """Return all podcasts the authenticated user is subscribed to."""
    return await supabase_service.get_podcast_subscriptions(current_user.id)


# ---------------------------------------------------------------------------
# Episode Progress (auth required)
# ---------------------------------------------------------------------------


@router.put("/progress", status_code=status.HTTP_200_OK)
async def update_progress(
    body: ProgressUpdate,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """Save listening progress for a podcast episode."""
    success = await supabase_service.upsert_episode_progress(
        user_id=current_user.id,
        episode_guid=body.episode_guid,
        rss_url=body.rss_url,
        position=body.position,
        completed=body.completed,
    )
    if not success:
        raise HTTPException(status_code=500, detail="Failed to save episode progress")
    return {
        "status": "saved",
        "episode_guid": body.episode_guid,
        "position": body.position,
        "completed": body.completed,
    }


@router.get("/progress/{episode_guid}")
async def get_progress(
    episode_guid: str,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """Retrieve listening progress for a specific podcast episode."""
    progress = await supabase_service.get_episode_progress(current_user.id, episode_guid)
    if progress is None:
        return {
            "episode_guid": episode_guid,
            "position": 0,
            "completed": False,
        }
    return {
        "episode_guid": episode_guid,
        "rss_url": progress.get("rss_url"),
        "position": progress.get("position", 0),
        "completed": progress.get("completed", False),
        "updated_at": progress.get("updated_at"),
    }
