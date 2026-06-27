import logging
from datetime import datetime, timezone

logger = logging.getLogger(__name__)


async def get_preferences(user_id: str) -> dict:
    """Get user preferences (liked_genres, liked_artists, onboarding_done) from Supabase."""
    try:
        from app.services.supabase_service import get_client
        client = get_client()
        res = (
            client.table("user_preferences")
            .select("liked_genres, liked_artists, onboarding_done")
            .eq("user_id", user_id)
            .limit(1)
            .execute()
        )
        rows = res.data if res else []
        return rows[0] if rows else {}
    except Exception as exc:
        logger.warning("get_preferences failed for %s: %s", user_id, exc)
        return {}


async def save_preferences(user_id: str, preferences: dict) -> bool:
    """Upsert user preferences. preferences dict may contain liked_genres, liked_artists, onboarding_done."""
    try:
        from app.services.supabase_service import get_client
        client = get_client()
        client.table("user_preferences").upsert(
            {
                "user_id": user_id,
                **preferences,
                "updated_at": datetime.now(timezone.utc).isoformat(),
            }
        ).execute()
        return True
    except Exception as exc:
        logger.error("save_preferences failed for %s: %s", user_id, exc)
        return False
