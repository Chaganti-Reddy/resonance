from datetime import datetime
from pydantic import BaseModel


class Song(BaseModel):
    id: str  # UUID
    external_id: str
    source: str  # 'youtube' | 'local'
    title: str
    artist: str
    album: str | None = None
    duration: int  # seconds
    thumbnail_url: str
    stream_url: str | None = None
    is_liked: bool = False
    is_cached: bool = False


class SearchResult(BaseModel):
    songs: list[Song]
    source: str
    query: str
    total: int


class StreamResponse(BaseModel):
    stream_url: str
    external_id: str
    source: str
    quality: str
    expires_at: datetime


class LyricsLine(BaseModel):
    time: float  # seconds
    text: str


class LyricsResult(BaseModel):
    synced: bool
    lines: list[LyricsLine]
    plain_text: str | None = None
