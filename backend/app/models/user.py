from datetime import datetime
from pydantic import BaseModel
from app.models.song import Song


class UserProfile(BaseModel):
    id: str
    username: str | None = None
    display_name: str | None = None
    avatar_url: str | None = None


class NowPlayingActivity(BaseModel):
    user: UserProfile
    song: Song | None
    played_at: datetime


class FollowRequest(BaseModel):
    user_id: str
