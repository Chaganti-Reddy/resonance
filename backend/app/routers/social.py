import logging
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel

from app.middleware.auth import get_current_user
from app.models.song import Song
from app.models.user import NowPlayingActivity, UserProfile
from app.services import supabase_service

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/social", tags=["social"])


class NowPlayingRequest(BaseModel):
    song: Optional[Song] = None


# ---------------------------------------------------------------------------
# Friends / Follow
# ---------------------------------------------------------------------------


@router.get("/friends", response_model=list[UserProfile])
async def get_friends(
    current_user: UserProfile = Depends(get_current_user),
) -> list[UserProfile]:
    """Return the list of users that the authenticated user follows."""
    return await supabase_service.get_friends(current_user.id)


@router.post("/follow/{user_id}", status_code=status.HTTP_201_CREATED)
async def follow_user(
    user_id: str,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """Follow another user."""
    if user_id == current_user.id:
        raise HTTPException(status_code=400, detail="Cannot follow yourself")
    success = await supabase_service.follow_user(current_user.id, user_id)
    if not success:
        raise HTTPException(status_code=500, detail="Failed to follow user")
    return {"status": "following", "user_id": user_id}


@router.delete("/follow/{user_id}", status_code=status.HTTP_204_NO_CONTENT)
async def unfollow_user(
    user_id: str,
    current_user: UserProfile = Depends(get_current_user),
) -> None:
    """Unfollow a user."""
    await supabase_service.unfollow_user(current_user.id, user_id)


# ---------------------------------------------------------------------------
# Activity Feed
# ---------------------------------------------------------------------------


@router.get("/feed", response_model=list[NowPlayingActivity])
async def get_feed(
    current_user: UserProfile = Depends(get_current_user),
) -> list[NowPlayingActivity]:
    """
    Return the now-playing activity of all users the authenticated user follows.
    """
    return await supabase_service.get_feed(current_user.id)


@router.post("/nowplaying", status_code=status.HTTP_200_OK)
async def update_now_playing(
    body: NowPlayingRequest,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """
    Update the authenticated user's current now-playing track.

    Send `{"song": null}` to clear the now-playing status.
    """
    await supabase_service.update_now_playing(current_user.id, body.song)
    return {"status": "updated"}


# ---------------------------------------------------------------------------
# User Search
# ---------------------------------------------------------------------------


@router.get("/users", response_model=list[UserProfile])
async def search_users(
    q: str = Query(..., min_length=1, description="Username or display name query"),
    current_user: UserProfile = Depends(get_current_user),
) -> list[UserProfile]:
    """Search for users by username or display name."""
    return await supabase_service.search_users(q)


# ---------------------------------------------------------------------------
# Friend Suggestions
# ---------------------------------------------------------------------------


@router.get("/suggestions", response_model=list[UserProfile])
async def get_friend_suggestions(
    current_user: UserProfile = Depends(get_current_user),
) -> list[UserProfile]:
    """
    Return up to 10 friend suggestions based on shared genre/artist taste.
    Excludes already-followed users and the current user.
    Falls back to any unfollowed DB users if no taste overlap found.
    """
    from app.services import preferences_service

    my_prefs = await preferences_service.get_preferences(current_user.id)
    my_genres = set(my_prefs.get("liked_genres") or [])
    my_artists = set(my_prefs.get("liked_artists") or [])

    following = await supabase_service.get_friends(current_user.id)
    excluded = {f.id for f in following} | {current_user.id}

    try:
        client = supabase_service.get_client()

        # Score every user that has preferences
        res = (
            client.table("user_preferences")
            .select("user_id, liked_genres, liked_artists")
            .execute()
        )
        scored: list[tuple[str, float]] = []
        for row in (res.data or []):
            uid = row.get("user_id", "")
            if uid in excluded:
                continue
            their_genres = set(row.get("liked_genres") or [])
            their_artists = set(row.get("liked_artists") or [])
            score = len(my_genres & their_genres) * 2 + len(my_artists & their_artists) * 3
            if score > 0:
                scored.append((uid, score))

        scored.sort(key=lambda x: x[1], reverse=True)
        top_ids = [uid for uid, _ in scored[:10]]

        if top_ids:
            prof_res = (
                client.table("profiles")
                .select("id, username, display_name, avatar_url")
                .in_("id", top_ids)
                .execute()
            )
            return [
                UserProfile(
                    id=r["id"],
                    username=r.get("username"),
                    display_name=r.get("display_name"),
                    avatar_url=r.get("avatar_url"),
                )
                for r in (prof_res.data or [])
            ]

        # Fallback: any unfollowed user
        fb = (
            client.table("profiles")
            .select("id, username, display_name, avatar_url")
            .neq("id", current_user.id)
            .limit(10)
            .execute()
        )
        return [
            UserProfile(
                id=r["id"],
                username=r.get("username"),
                display_name=r.get("display_name"),
                avatar_url=r.get("avatar_url"),
            )
            for r in (fb.data or [])
            if r["id"] not in excluded
        ][:10]

    except Exception as exc:
        logger.warning("Friend suggestions failed: %s", exc)
        return []
