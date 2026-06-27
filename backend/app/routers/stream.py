import asyncio
import mimetypes

from fastapi import APIRouter, HTTPException, Query
from fastapi.responses import FileResponse, Response

from app.models.song import StreamResponse
from app.services import local_service, music_orchestrator

router = APIRouter(prefix="/api", tags=["stream"])


@router.get("/stream", response_model=StreamResponse)
async def get_stream(
    external_id: str = Query(..., description="Track external ID"),
    source: str = Query(default="youtube", description="Source: youtube | local"),
    quality: str = Query(default="high", description="Audio quality: low | medium | high"),
) -> StreamResponse:
    """
    Retrieve the direct CDN stream URL for a track.

    The client uses the returned stream_url to stream audio directly from the CDN.
    This server never proxies audio data. Stream URLs are cached for 6 hours.
    """
    try:
        return await music_orchestrator.get_stream_url(
            external_id=external_id,
            source=source,
            quality=quality,
        )
    except ValueError as exc:
        raise HTTPException(status_code=404, detail=str(exc))
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Failed to get stream URL: {exc}")


@router.get("/local/artwork/{file_path:path}")
async def serve_local_artwork(file_path: str) -> Response:
    """
    Return embedded cover art for a local audio file.

    Returns 404 if the file has no embedded artwork.
    """
    resolved = local_service.resolve_local_path(file_path)
    if resolved is None:
        raise HTTPException(status_code=404, detail="Local file not found")

    loop = asyncio.get_event_loop()
    artwork = await loop.run_in_executor(
        None, local_service.get_artwork_bytes, resolved
    )
    if not artwork:
        raise HTTPException(status_code=404, detail="No embedded artwork")

    # Detect PNG vs JPEG by magic bytes
    mime = "image/png" if artwork[:4] == b"\x89PNG" else "image/jpeg"
    return Response(
        content=artwork,
        media_type=mime,
        headers={"Cache-Control": "public, max-age=86400"},
    )


@router.get("/local/file/{file_path:path}")
async def serve_local_file(file_path: str) -> FileResponse:
    """
    Serve a local audio file from LOCAL_MUSIC_PATH.

    Security: path traversal is prevented by resolve_local_path().
    """
    resolved = local_service.resolve_local_path(file_path)
    if resolved is None:
        raise HTTPException(status_code=404, detail="Local file not found")

    mime_type, _ = mimetypes.guess_type(str(resolved))
    if not mime_type:
        mime_type = "audio/mpeg"

    return FileResponse(
        path=str(resolved),
        media_type=mime_type,
        filename=resolved.name,
        headers={"Accept-Ranges": "bytes"},
    )
