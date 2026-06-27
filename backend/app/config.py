from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    # Supabase
    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_service_key: str = ""

    # Redis
    redis_url: str = "redis://redis:6379"

    # Local music
    local_music_path: str = "/music"

    # App
    secret_key: str = "changeme"

    # Computed helpers
    @property
    def redis_host(self) -> str:
        """Extract host from redis_url."""
        try:
            url = self.redis_url.replace("redis://", "")
            return url.split(":")[0]
        except Exception:
            return "redis"

    @property
    def redis_port(self) -> int:
        """Extract port from redis_url."""
        try:
            url = self.redis_url.replace("redis://", "")
            parts = url.split(":")
            return int(parts[1]) if len(parts) > 1 else 6379
        except Exception:
            return 6379

    @property
    def supabase_jwks_url(self) -> str:
        """JWKS endpoint for verifying Supabase JWTs."""
        return f"{self.supabase_url}/auth/v1/.well-known/jwks.json"


@lru_cache()
def get_settings() -> Settings:
    return Settings()
