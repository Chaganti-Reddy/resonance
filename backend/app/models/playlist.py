from datetime import datetime
from pydantic import BaseModel
from app.models.song import Song


class Playlist(BaseModel):
    id: str
    user_id: str
    name: str
    description: str | None = None
    thumbnail_url: str | None = None
    is_public: bool = False
    is_collaborative: bool = False
    songs: list[Song] = []
    created_at: datetime


class CreatePlaylistRequest(BaseModel):
    name: str
    description: str | None = None
    is_public: bool = False
    is_collaborative: bool = False


class UpdatePlaylistRequest(BaseModel):
    name: str | None = None
    description: str | None = None
    thumbnail_url: str | None = None
    is_public: bool | None = None
    is_collaborative: bool | None = None


class AddSongRequest(BaseModel):
    song: Song
