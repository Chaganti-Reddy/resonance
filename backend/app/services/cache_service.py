import json
import logging
from typing import Any, Awaitable, Callable, Optional

import redis.asyncio as aioredis

from app.config import get_settings

logger = logging.getLogger(__name__)

# Module-level connection pool shared across all requests
_redis_pool: aioredis.ConnectionPool | None = None
_redis_client: aioredis.Redis | None = None


def _get_client() -> aioredis.Redis:
    """Return (or lazily create) the shared async Redis client."""
    global _redis_pool, _redis_client
    if _redis_client is None:
        settings = get_settings()
        _redis_pool = aioredis.ConnectionPool.from_url(
            settings.redis_url,
            max_connections=20,
            decode_responses=True,
        )
        _redis_client = aioredis.Redis(connection_pool=_redis_pool)
    return _redis_client


async def ping() -> bool:
    """Return True if Redis is reachable."""
    try:
        client = _get_client()
        await client.ping()  # type: ignore[misc]
        return True
    except Exception as exc:
        logger.warning("Redis ping failed: %s", exc)
        return False


async def get(key: str) -> Optional[str]:
    """Retrieve a cached value by key. Returns None on miss or error."""
    try:
        client = _get_client()
        value = await client.get(key)
        return value
    except Exception as exc:
        logger.warning("Redis GET error for key '%s': %s", key, exc)
        return None


async def set(key: str, value: str, ttl_seconds: int = 3600) -> bool:
    """Store a value in cache with TTL. Returns True on success."""
    try:
        client = _get_client()
        await client.setex(key, ttl_seconds, value)
        return True
    except Exception as exc:
        logger.warning("Redis SET error for key '%s': %s", key, exc)
        return False


async def delete(key: str) -> bool:
    """Delete a cache key. Returns True on success."""
    try:
        client = _get_client()
        await client.delete(key)
        return True
    except Exception as exc:
        logger.warning("Redis DELETE error for key '%s': %s", key, exc)
        return False


async def get_or_set(
    key: str,
    factory_fn: Callable[[], Awaitable[Any]],
    ttl_seconds: int = 3600,
) -> Any:
    """
    Check cache for key; if miss call factory_fn, store result, return it.
    factory_fn must be an async callable that returns a JSON-serialisable value.
    On Redis failure the factory is still called — cache is best-effort.
    """
    cached = await get(key)
    if cached is not None:
        try:
            return json.loads(cached)
        except json.JSONDecodeError:
            return cached

    result = await factory_fn()
    if result is not None:
        try:
            serialized = json.dumps(result, default=str)
            await set(key, serialized, ttl_seconds)
        except Exception as exc:
            logger.warning("Failed to serialise result for cache key '%s': %s", key, exc)

    return result


async def get_json(key: str) -> Any:
    """Retrieve and deserialise a JSON-cached value."""
    raw = await get(key)
    if raw is None:
        return None
    try:
        return json.loads(raw)
    except json.JSONDecodeError:
        return raw


async def set_json(key: str, value: Any, ttl_seconds: int = 3600) -> bool:
    """Serialise value as JSON and store in cache."""
    try:
        serialized = json.dumps(value, default=str)
        return await set(key, serialized, ttl_seconds)
    except Exception as exc:
        logger.warning("Failed to JSON-encode value for key '%s': %s", key, exc)
        return False
