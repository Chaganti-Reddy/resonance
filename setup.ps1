#Requires -Version 5.1
<#
.SYNOPSIS
    Resonance Music App — Windows setup script.

.DESCRIPTION
    1. Verifies Docker is running.
    2. Copies .env.example to .env if .env does not exist.
    3. Creates the ./music directory for local music files.
    4. Builds and starts all services with docker-compose.
    5. Polls the backend health endpoint until it responds (or times out).
    6. Prints success message with URLs and next steps.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ── Colour helpers ──────────────────────────────────────────────────────────
function Write-Step   { param($msg) Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Write-OK     { param($msg) Write-Host "    [OK] $msg" -ForegroundColor Green }
function Write-Warn   { param($msg) Write-Host "    [WARN] $msg" -ForegroundColor Yellow }
function Write-Fail   { param($msg) Write-Host "`n[FAIL] $msg" -ForegroundColor Red; exit 1 }

# ── Step 1: Check Docker ─────────────────────────────────────────────────────
Write-Step "Checking Docker..."

try {
    $dockerInfo = docker info 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "Docker is not running. Please start Docker Desktop and try again."
    }
    Write-OK "Docker is running."
} catch {
    Write-Fail "Docker command not found. Please install Docker Desktop from https://www.docker.com/products/docker-desktop"
}

# ── Step 2: Copy .env.example → .env ────────────────────────────────────────
Write-Step "Checking environment file..."

$envFile        = Join-Path $PSScriptRoot ".env"
$envExampleFile = Join-Path $PSScriptRoot ".env.example"

if (Test-Path $envFile) {
    Write-OK ".env already exists — skipping copy."
} else {
    if (-not (Test-Path $envExampleFile)) {
        Write-Fail ".env.example not found. Please ensure you are running this script from the project root."
    }
    Copy-Item $envExampleFile $envFile
    Write-OK "Copied .env.example to .env"
    Write-Warn "Remember to edit .env and set your SUPABASE_URL, SUPABASE_ANON_KEY, and SUPABASE_SERVICE_KEY before using the app."
}

# ── Step 3: Create ./music directory ────────────────────────────────────────
Write-Step "Ensuring ./music directory exists..."

$musicDir = Join-Path $PSScriptRoot "music"
if (-not (Test-Path $musicDir)) {
    New-Item -ItemType Directory -Path $musicDir | Out-Null
    Write-OK "Created $musicDir"
} else {
    Write-OK "./music directory already exists."
}

# ── Step 4: docker-compose up ───────────────────────────────────────────────
Write-Step "Building and starting services (this may take a few minutes on first run)..."

Push-Location $PSScriptRoot
try {
    docker compose up -d --build
    if ($LASTEXITCODE -ne 0) {
        Write-Fail "docker compose failed. Check the output above for errors."
    }
    Write-OK "Services started."
} finally {
    Pop-Location
}

# ── Step 5: Wait for backend health ─────────────────────────────────────────
Write-Step "Waiting for backend to become healthy..."

$healthUrl  = "http://localhost:8000/health"
$maxSeconds = 60
$pollEvery  = 2
$elapsed    = 0
$healthy    = $false

while ($elapsed -lt $maxSeconds) {
    try {
        $response = Invoke-WebRequest -Uri $healthUrl -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
        if ($response.StatusCode -eq 200) {
            $healthy = $true
            break
        }
    } catch {
        # Not ready yet — keep waiting
    }
    Write-Host "    Waiting... ($elapsed/$maxSeconds s)" -ForegroundColor DarkGray
    Start-Sleep -Seconds $pollEvery
    $elapsed += $pollEvery
}

if (-not $healthy) {
    Write-Warn "Backend did not respond within ${maxSeconds}s."
    Write-Warn "It may still be starting. Check logs with: docker compose logs backend"
} else {
    Write-OK "Backend is healthy at $healthUrl"
}

# ── Step 6: Success message ──────────────────────────────────────────────────
Write-Host ""
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host "  Resonance is up and running!" -ForegroundColor Magenta
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "  Backend API   : http://localhost:8000" -ForegroundColor White
Write-Host "  API Docs      : http://localhost:8000/docs" -ForegroundColor White
Write-Host "  Redis         : localhost:6379" -ForegroundColor White
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Open .env and fill in your Supabase credentials:" -ForegroundColor White
Write-Host "       SUPABASE_URL        = https://<your-project>.supabase.co" -ForegroundColor DarkGray
Write-Host "       SUPABASE_ANON_KEY   = <anon-key from Supabase dashboard>" -ForegroundColor DarkGray
Write-Host "       SUPABASE_SERVICE_KEY= <service-role key from Supabase dashboard>" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  2. Run the Supabase SQL schema:" -ForegroundColor White
Write-Host "       - Go to your Supabase project -> SQL Editor" -ForegroundColor DarkGray
Write-Host "       - Paste and run the contents of supabase\schema.sql" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  3. Restart the backend to pick up new env values:" -ForegroundColor White
Write-Host "       docker compose restart backend" -ForegroundColor DarkGray
Write-Host ""
Write-Host "  4. Add local music:" -ForegroundColor White
Write-Host "       Drop MP3/FLAC/OGG files into the .\music folder." -ForegroundColor DarkGray
Write-Host ""
Write-Host "  5. Run the Flutter app:" -ForegroundColor White
Write-Host "       cd musicapp" -ForegroundColor DarkGray
Write-Host "       flutter run" -ForegroundColor DarkGray
Write-Host ""
Write-Host "Useful commands:" -ForegroundColor Yellow
Write-Host "  docker compose logs -f backend   # stream backend logs" -ForegroundColor DarkGray
Write-Host "  docker compose down              # stop all services" -ForegroundColor DarkGray
Write-Host "  docker compose down -v           # stop and remove volumes" -ForegroundColor DarkGray
Write-Host ""
