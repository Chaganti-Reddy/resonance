from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.middleware.auth import get_current_user
from app.models.playlist import (
    AddSongRequest,
    CreatePlaylistRequest,
    Playlist,
    UpdatePlaylistRequest,
)
from app.models.song import Song
from app.models.user import UserProfile
from app.services import supabase_service

router = APIRouter(prefix="/api/library", tags=["library"])


# ---------------------------------------------------------------------------
# Liked Songs
# ---------------------------------------------------------------------------


@router.get("/liked", response_model=list[Song])
async def get_liked_songs(
    current_user: UserProfile = Depends(get_current_user),
) -> list[Song]:
    """Return all songs liked by the authenticated user."""
    return await supabase_service.get_liked_songs(current_user.id)


@router.post("/liked", status_code=status.HTTP_201_CREATED)
async def like_song(
    body: AddSongRequest,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """Add a song to the authenticated user's liked songs."""
    await supabase_service.like_song(current_user.id, body.song)
    return {"status": "liked", "external_id": body.song.external_id}


@router.delete("/liked/{external_id}", status_code=status.HTTP_204_NO_CONTENT)
async def unlike_song(
    external_id: str,
    current_user: UserProfile = Depends(get_current_user),
) -> None:
    """Remove a song from the authenticated user's liked songs."""
    await supabase_service.unlike_song(current_user.id, external_id)


# ---------------------------------------------------------------------------
# Playlists
# ---------------------------------------------------------------------------


@router.get("/playlists", response_model=list[Playlist])
async def get_playlists(
    current_user: UserProfile = Depends(get_current_user),
) -> list[Playlist]:
    """Return all playlists owned by the authenticated user."""
    return await supabase_service.get_playlists(current_user.id)


@router.post("/playlists", response_model=Playlist, status_code=status.HTTP_201_CREATED)
async def create_playlist(
    body: CreatePlaylistRequest,
    current_user: UserProfile = Depends(get_current_user),
) -> Playlist:
    """Create a new playlist for the authenticated user."""
    playlist = await supabase_service.create_playlist(
        user_id=current_user.id,
        name=body.name,
        description=body.description,
        is_public=body.is_public,
        is_collaborative=body.is_collaborative,
    )
    if playlist is None:
        raise HTTPException(status_code=500, detail="Failed to create playlist")
    return playlist


@router.get("/playlists/{playlist_id}", response_model=Playlist)
async def get_playlist(
    playlist_id: str,
    current_user: UserProfile = Depends(get_current_user),
) -> Playlist:
    """Retrieve a specific playlist (must belong to the authenticated user)."""
    playlist = await supabase_service.get_playlist(playlist_id, current_user.id)
    if playlist is None:
        raise HTTPException(status_code=404, detail="Playlist not found")
    return playlist


@router.put("/playlists/{playlist_id}", response_model=Playlist)
async def update_playlist(
    playlist_id: str,
    body: UpdatePlaylistRequest,
    current_user: UserProfile = Depends(get_current_user),
) -> Playlist:
    """Update a playlist's metadata (must belong to the authenticated user)."""
    updates = body.model_dump(exclude_none=True)
    if not updates:
        raise HTTPException(status_code=400, detail="No fields to update")

    playlist = await supabase_service.update_playlist(
        playlist_id=playlist_id,
        user_id=current_user.id,
        updates=updates,
    )
    if playlist is None:
        raise HTTPException(status_code=404, detail="Playlist not found or update failed")
    return playlist


@router.delete("/playlists/{playlist_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_playlist(
    playlist_id: str,
    current_user: UserProfile = Depends(get_current_user),
) -> None:
    """Delete a playlist (must belong to the authenticated user)."""
    success = await supabase_service.delete_playlist(playlist_id, current_user.id)
    if not success:
        raise HTTPException(status_code=404, detail="Playlist not found")


@router.post(
    "/playlists/{playlist_id}/songs",
    status_code=status.HTTP_201_CREATED,
)
async def add_song_to_playlist(
    playlist_id: str,
    body: AddSongRequest,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """Add a song to a playlist (must belong to the authenticated user)."""
    success = await supabase_service.add_song_to_playlist(
        playlist_id=playlist_id,
        user_id=current_user.id,
        song=body.song,
    )
    if not success:
        raise HTTPException(status_code=500, detail="Failed to add song to playlist")
    return {"status": "added", "playlist_id": playlist_id, "external_id": body.song.external_id}


@router.delete(
    "/playlists/{playlist_id}/songs/{external_id}",
    status_code=status.HTTP_204_NO_CONTENT,
)
async def remove_song_from_playlist(
    playlist_id: str,
    external_id: str,
    current_user: UserProfile = Depends(get_current_user),
) -> None:
    """Remove a song from a playlist (must belong to the authenticated user)."""
    await supabase_service.remove_song_from_playlist(
        playlist_id=playlist_id,
        user_id=current_user.id,
        external_id=external_id,
    )


# ---------------------------------------------------------------------------
# Play History
# ---------------------------------------------------------------------------


@router.get("/top-played", response_model=list[Song])
async def get_top_played(
    limit: int = Query(default=20, ge=1, le=50),
    days: int = Query(default=90, ge=7, le=365),
    current_user: UserProfile = Depends(get_current_user),
) -> list[Song]:
    """Return user's most played songs in the last N days."""
    return await supabase_service.get_top_played(current_user.id, limit=limit, days=days)


class HistoryRequest(AddSongRequest):
    duration_played: int = 0


@router.post("/history", status_code=status.HTTP_201_CREATED)
async def add_to_history(
    body: HistoryRequest,
    current_user: UserProfile = Depends(get_current_user),
) -> dict:
    """Record a song play in the user's history."""
    await supabase_service.add_to_history(
        user_id=current_user.id,
        song=body.song,
        duration_played=body.duration_played,
    )
    return {"status": "recorded"}


@router.get("/history", response_model=list[Song])
async def get_history(
    limit: int = Query(default=50, ge=1, le=200),
    current_user: UserProfile = Depends(get_current_user),
) -> list[Song]:
    """Return the authenticated user's recent play history."""
    return await supabase_service.get_history(current_user.id, limit=limit)
