from datetime import datetime
from pydantic import BaseModel


class Podcast(BaseModel):
    rss_url: str
    title: str
    author: str
    thumbnail_url: str | None = None
    description: str | None = None


class PodcastEpisode(BaseModel):
    guid: str
    podcast_rss_url: str
    title: str
    description: str | None = None
    audio_url: str
    duration: int
    pub_date: datetime
    position: int = 0
    completed: bool = False


class ProgressUpdate(BaseModel):
    episode_guid: str
    rss_url: str
    position: int
    completed: bool = False
