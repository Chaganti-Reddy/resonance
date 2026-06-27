FROM python:3.11-slim

# Install system deps for yt-dlp (ffmpeg) and health check (curl)
RUN apt-get update && apt-get install -y ffmpeg curl && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

# yt-dlp auto-update on startup (non-fatal if it fails)
RUN yt-dlp -U || true

EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000", "--reload"]
