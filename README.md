# Resonance

A full-featured music streaming app built with Flutter, FastAPI, Redis, and Supabase. Stream from YouTube, Jamendo, and Internet Archive, manage playlists, follow friends, and play your own local music library — all from a single beautiful app.

---

## Quick Start (3 steps)

```powershell
# 1. Clone the repository and enter the project folder
git clone https://github.com/your-org/resonance.git
cd resonance

# 2. Run the automated setup script (requires Docker Desktop running)
.\setup.ps1

# 3. Open the app
cd musicapp
flutter run          # connects to the backend at http://localhost:8000
```

> **Windows only**: The setup script requires PowerShell 5.1+ and Docker Desktop. See the Full Setup Guide below for macOS/Linux.

---

## Full Setup Guide

### Prerequisites

| Tool | Minimum version | Download |
|---|---|---|
| Docker Desktop | 24+ | https://www.docker.com/products/docker-desktop |
| Flutter SDK | 3.19+ | https://flutter.dev/docs/get-started/install |
| Dart SDK | bundled with Flutter | — |
| Git | any | https://git-scm.com |

---

### 1. Supabase Setup

Resonance uses Supabase for authentication, the database, and realtime social features.

**Create a Supabase project:**

1. Go to [supabase.com](https://supabase.com) and sign in.
2. Click **New project**, choose a name (e.g. `resonance`), set a database password, and pick a region.
3. Wait for the project to be provisioned (~1 minute).

**Run the database schema:**

1. In your Supabase project, navigate to **SQL Editor** (left sidebar).
2. Click **New query**.
3. Open `supabase/schema.sql` from this repo, copy the entire contents, and paste it into the editor.
4. Click **Run**. You should see "Success. No rows returned."

**Copy your API keys:**

1. In the Supabase dashboard go to **Project Settings → API**.
2. Copy **Project URL** → paste as `SUPABASE_URL` in your `.env`.
3. Copy **anon / public** key → paste as `SUPABASE_ANON_KEY`.
4. Copy **service_role** key → paste as `SUPABASE_SERVICE_KEY`.

---

### 2. Configure `.env`

`setup.ps1` automatically copies `.env.example` to `.env`. Open `.env` and fill in at minimum:

```env
SUPABASE_URL=https://xxxxxxxxxxxx.supabase.co
SUPABASE_ANON_KEY=eyJhbGc...
SUPABASE_SERVICE_KEY=eyJhbGc...
SECRET_KEY=replace-with-a-long-random-string
```

Optional streaming sources:

```env
# Free Jamendo API client ID — register at https://devportal.jamendo.com
JAMENDO_CLIENT_ID=your_client_id
# Internet Archive is used automatically — no API key required
```

---

### 3. Start the Backend

```powershell
# From the project root:
docker compose up -d --build
```

This starts:
- **resonance_backend** on port `8000`
- **resonance_redis** on port `6379`

Verify everything is healthy:

```powershell
docker compose ps
curl http://localhost:8000/health
```

---

### 4. Configure the Flutter App

Open `musicapp/lib/config/app_config.dart` (or equivalent) and set the backend URL:

```dart
const String kApiBaseUrl = 'http://10.0.2.2:8000';  // Android emulator
// const String kApiBaseUrl = 'http://localhost:8000'; // iOS simulator / web
```

Also add your Supabase credentials to `musicapp/lib/config/app_config.dart` or via `--dart-define` at build time:

```dart
const String kSupabaseUrl    = 'https://xxxxxxxxxxxx.supabase.co';
const String kSupabaseAnonKey = 'eyJhbGc...';
```

---

## Features

### Music Streaming
- Search and stream from **YouTube** (via yt-dlp), **Jamendo**, and **Internet Archive**
- Play **local music files** from the `./music` folder (MP3, FLAC, OGG, M4A)
- Background audio playback with lock-screen controls
- Gapless playback and crossfade

### Library Management
- Like songs and build a personal library
- Create, edit, and delete playlists
- **Collaborative playlists** — invite friends to add tracks
- Drag-and-drop playlist reordering

### Podcasts
- Subscribe to any RSS podcast feed
- Auto-download new episodes
- Resume playback from where you left off (position sync via Supabase)

### Social
- Follow other users
- **Now Playing** feed — see what your friends are listening to in real time (powered by Supabase Realtime)
- Public playlists discoverable by other users

### Discovery
- Listening history with play counts
- Recently played
- Recommended based on history (backend feature)

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│  Flutter App (musicapp/)                                        │
│  Riverpod state management · just_audio · flutter_bloc         │
└────────────────────┬───────────────────────┬────────────────────┘
                     │ REST / HTTP            │ Realtime WebSocket
                     ▼                        ▼
┌──────────────────────────┐    ┌─────────────────────────────────┐
│  FastAPI Backend          │    │  Supabase                       │
│  (backend/)               │    │  - PostgreSQL database          │
│  - Search aggregation     │    │  - Auth (email, OAuth)          │
│  - yt-dlp stream proxy    │    │  - Row Level Security           │
│  - Podcast RSS parsing    │    │  - Realtime (now_playing table)  │
│  - Local music scanning   │    └─────────────────────────────────┘
└──────────┬───────────────┘
           │
           ▼
┌──────────────────────────┐
│  Redis (redis:7-alpine)   │
│  - Search result cache    │
│  - Stream URL cache       │
│  - Session data           │
└──────────────────────────┘
```

**Data flow for streaming:**

1. Flutter sends `GET /stream/{source}/{external_id}` to FastAPI.
2. FastAPI checks Redis for a cached stream URL (TTL ~5 min).
3. On cache miss, yt-dlp / Jamendo / Internet Archive resolves the direct audio URL.
4. URL is cached in Redis and returned to Flutter.
5. Flutter's `just_audio` player opens the direct URL for progressive streaming.
6. Flutter writes a `now_playing` upsert to Supabase directly, triggering Realtime for followers.

---

## Tech Stack

| Layer | Technology |
|---|---|
| Mobile / Web client | Flutter 3 (Dart) |
| State management | Riverpod |
| Audio engine | just_audio + audio_service |
| Backend API | Python 3.11, FastAPI, Uvicorn |
| Stream extraction | yt-dlp, Jamendo API, Internet Archive |
| Cache | Redis 7 |
| Database | PostgreSQL (via Supabase) |
| Auth | Supabase Auth (email + Google OAuth) |
| Realtime | Supabase Realtime (PostgreSQL logical replication) |
| Containerisation | Docker, Docker Compose |
| CI/CD | GitHub Actions (see `.github/workflows/`) |

---

## Adding Local Music

Drop any supported audio files into the `./music` folder at the project root. The folder is mounted into the backend container at `/music` via the Docker volume in `docker-compose.yml`.

```
resonance/
  music/               ← put your files here
    artist - song.mp3
    album/
      track01.flac
      track02.flac
```

Supported formats: **MP3, FLAC, OGG, M4A, AAC, WAV, OPUS**

The backend scans `/music` on startup and exposes the tracks through the local source in the search API. The Flutter app displays them under **Library → Local**.

---

## API Documentation

FastAPI generates interactive API documentation automatically:

| Interface | URL |
|---|---|
| Swagger UI (interactive) | http://localhost:8000/docs |
| ReDoc (readable) | http://localhost:8000/redoc |
| OpenAPI JSON | http://localhost:8000/openapi.json |

Key endpoints:

```
GET  /health                          Health check
GET  /search?q=...&source=all         Search across all sources
GET  /stream/{source}/{external_id}   Get streamable audio URL
GET  /local/tracks                    List local music files
POST /history                         Record a play event
GET  /podcast/parse?url=...           Parse an RSS podcast feed
```

---

## Building & Running Flutter

### Run on an Android emulator or connected device

```bash
cd musicapp
flutter pub get
flutter run
```

### Run as a web app (browser)

```bash
cd musicapp
flutter run -d web-server --web-port 3000
# Open http://localhost:3000 in your browser
```

### Build a release APK for Android

```bash
cd musicapp
flutter build apk --release
# Output: musicapp/build/app/outputs/flutter-apk/app-release.apk
```

### Build an Android App Bundle (recommended for Play Store)

```bash
cd musicapp
flutter build appbundle --release
```

### Build for iOS (requires macOS + Xcode)

```bash
cd musicapp
flutter build ios --release
```

---

## Useful Docker Commands

```powershell
# View live backend logs
docker compose logs -f backend

# Restart just the backend (e.g. after editing .env)
docker compose restart backend

# Stop all services
docker compose down

# Stop all services AND delete Redis data volume
docker compose down -v

# Open a shell inside the backend container
docker compose exec backend bash

# Check Redis keys
docker compose exec redis redis-cli keys "*"
```

---

## Project Structure

```
resonance/
├── backend/                 FastAPI application
│   ├── main.py              App entry point, route registration
│   ├── requirements.txt     Python dependencies
│   ├── Dockerfile
│   └── routers/             Route modules (search, stream, local, podcast…)
├── musicapp/                Flutter application
│   ├── lib/
│   │   ├── main.dart
│   │   ├── config/          App-wide constants and Supabase init
│   │   ├── models/          Dart data classes
│   │   ├── providers/       Riverpod providers
│   │   ├── screens/         UI pages
│   │   └── widgets/         Reusable UI components
│   └── pubspec.yaml
├── supabase/
│   └── schema.sql           Complete database schema + RLS policies
├── music/                   Local music files (git-ignored)
├── docker-compose.yml
├── .env.example
├── setup.ps1                One-command Windows setup
└── README.md
```

---

## Contributing

1. Fork the repo and create a feature branch: `git checkout -b feature/my-feature`
2. Make your changes with tests where applicable.
3. Open a pull request against `main`.

---

## License

MIT © Resonance Contributors
