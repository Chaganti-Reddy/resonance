import logging
import sys
from contextlib import asynccontextmanager

import uvicorn
from fastapi import FastAPI, HTTPException, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import get_settings
from app.routers import (
    artists,
    library,
    lyrics,
    podcasts,
    preferences,
    radio,
    recommendations,
    search,
    social,
    stream,
)
from app.services import cache_service

# ---------------------------------------------------------------------------
# Logging setup
# ---------------------------------------------------------------------------

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s — %(message)s",
    handlers=[logging.StreamHandler(sys.stdout)],
)
logger = logging.getLogger("musicapp")


# ---------------------------------------------------------------------------
# Lifespan (startup / shutdown)
# ---------------------------------------------------------------------------


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup
    settings = get_settings()
    logger.info("Starting Music Streaming API")
    logger.info("Supabase URL: %s", settings.supabase_url or "(not set)")

    redis_ok = await cache_service.ping()
    if redis_ok:
        logger.info("Redis connected at %s", settings.redis_url)
    else:
        logger.warning(
            "Redis not reachable at %s — caching disabled, app will still work",
            settings.redis_url,
        )

    yield

    # Shutdown
    logger.info("Music Streaming API shutting down")


# ---------------------------------------------------------------------------
# App factory
# ---------------------------------------------------------------------------


def create_app() -> FastAPI:
    settings = get_settings()

    app = FastAPI(
        title="Music Streaming API",
        description=(
            "FastAPI backend for Resonance music app. "
            "Sources: Invidious/YouTube (primary) + local files. "
            "Provides search, stream URLs, lyrics, radio, playlists, "
            "social features, and podcast support."
        ),
        version="1.0.0",
        lifespan=lifespan,
    )

    # -----------------------------------------------------------------------
    # CORS — allow all origins for development
    # -----------------------------------------------------------------------
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # -----------------------------------------------------------------------
    # Routers
    # -----------------------------------------------------------------------
    app.include_router(artists.router)
    app.include_router(search.router)
    app.include_router(stream.router)
    app.include_router(lyrics.router)
    app.include_router(radio.router)
    app.include_router(recommendations.router)
    app.include_router(library.router)
    app.include_router(social.router)
    app.include_router(podcasts.router)
    app.include_router(preferences.router)

    # -----------------------------------------------------------------------
    # Health check
    # -----------------------------------------------------------------------

    @app.get("/health", tags=["health"])
    async def health_check() -> dict:
        """Basic health check. Returns Redis connectivity status."""
        redis_ok = await cache_service.ping()
        return {
            "status": "ok",
            "redis": "connected" if redis_ok else "disconnected",
        }

    # -----------------------------------------------------------------------
    # Exception handlers
    # -----------------------------------------------------------------------

    @app.exception_handler(HTTPException)
    async def http_exception_handler(request: Request, exc: HTTPException) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content={"error": exc.detail, "status_code": exc.status_code},
        )

    @app.exception_handler(ValueError)
    async def value_error_handler(request: Request, exc: ValueError) -> JSONResponse:
        return JSONResponse(
            status_code=status.HTTP_400_BAD_REQUEST,
            content={"error": str(exc), "status_code": 400},
        )

    @app.exception_handler(Exception)
    async def generic_exception_handler(request: Request, exc: Exception) -> JSONResponse:
        logger.error("Unhandled exception on %s %s: %s", request.method, request.url, exc, exc_info=True)
        return JSONResponse(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            content={"error": "Internal server error", "status_code": 500},
        )

    return app


app = create_app()


# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    uvicorn.run(
        "main:app",
        host="0.0.0.0",
        port=8000,
        reload=True,
        log_level="info",
    )
