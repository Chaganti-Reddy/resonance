import logging
from typing import Optional

import httpx
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import JWTError, jwt

from app.config import get_settings
from app.models.user import UserProfile

logger = logging.getLogger(__name__)

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/auth/token", auto_error=False)

# In-memory JWKS cache to avoid hitting Supabase on every request
_jwks_cache: dict | None = None


async def _fetch_jwks() -> dict:
    """Fetch JWKS from Supabase and cache in-memory."""
    global _jwks_cache
    if _jwks_cache is not None:
        return _jwks_cache

    settings = get_settings()
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(settings.supabase_jwks_url)
            response.raise_for_status()
            _jwks_cache = response.json()
            return _jwks_cache or {}
    except Exception as exc:
        logger.warning("Failed to fetch JWKS from Supabase: %s", exc)
        return {}


def _find_public_key(jwks: dict, kid: str | None) -> dict | None:
    """Find the matching key from JWKS by kid."""
    keys = jwks.get("keys", [])
    if not keys:
        return None
    if kid is None:
        return keys[0]
    for key in keys:
        if key.get("kid") == kid:
            return key
    return keys[0]  # fall back to first key


async def _verify_supabase_token(token: str) -> dict:
    """
    Verify a Supabase JWT.

    Supabase tokens are standard JWTs signed with the project's secret.
    We try JWKS verification first; if JWKS is unavailable we fall back
    to verifying with SUPABASE_ANON_KEY (which Supabase also uses as
    the HS256 secret for anon tokens in older projects).
    """
    settings = get_settings()

    # 1. Try JWKS (RS256 / ES256 keys)
    try:
        headers = jwt.get_unverified_header(token)
        kid = headers.get("kid")
        alg = headers.get("alg", "RS256")

        if alg in ("RS256", "ES256"):
            jwks = await _fetch_jwks()
            key = _find_public_key(jwks, kid)
            if key:
                payload = jwt.decode(
                    token,
                    key,
                    algorithms=[alg],
                    audience="authenticated",
                    options={"verify_aud": False},
                )
                return payload
    except JWTError:
        pass
    except Exception as exc:
        logger.debug("JWKS verification failed: %s", exc)

    # 2. Fallback: HS256 with service key or anon key
    for secret in (settings.supabase_service_key, settings.supabase_anon_key):
        if not secret:
            continue
        try:
            payload = jwt.decode(
                token,
                secret,
                algorithms=["HS256"],
                options={"verify_aud": False},
            )
            return payload
        except JWTError:
            continue

    raise JWTError("Token could not be verified with any available key")


async def get_current_user(token: str = Depends(oauth2_scheme)) -> UserProfile:
    """FastAPI dependency that requires a valid Supabase JWT."""
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )

    if not token:
        raise credentials_exception

    try:
        payload = await _verify_supabase_token(token)
        user_id: str | None = payload.get("sub")
        if not user_id:
            raise credentials_exception

        # Extract optional profile fields from token metadata
        user_metadata: dict = payload.get("user_metadata", {}) or {}
        app_metadata: dict = payload.get("app_metadata", {}) or {}

        return UserProfile(
            id=user_id,
            username=user_metadata.get("username") or app_metadata.get("username"),
            display_name=user_metadata.get("full_name")
            or user_metadata.get("display_name")
            or user_metadata.get("name"),
            avatar_url=user_metadata.get("avatar_url"),
        )
    except HTTPException:
        raise
    except JWTError as exc:
        logger.debug("JWT verification failed: %s", exc)
        raise credentials_exception
    except Exception as exc:
        logger.error("Unexpected auth error: %s", exc)
        raise credentials_exception


async def get_optional_user(
    token: str = Depends(oauth2_scheme),
) -> Optional[UserProfile]:
    """FastAPI dependency that returns the user or None if no/invalid token."""
    if not token:
        return None
    try:
        return await get_current_user(token)
    except HTTPException:
        return None
