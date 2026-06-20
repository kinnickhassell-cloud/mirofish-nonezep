$ErrorActionPreference = "Stop"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$BackendDir = Join-Path $RepoRoot "backend"
$Python = Join-Path $BackendDir ".venv\Scripts\python.exe"

if (-not (Test-Path $Python)) {
    Write-Error "Backend virtual environment is missing. Run: npm run setup:backend"
}

if (-not (Test-Path (Join-Path $RepoRoot ".env"))) {
    Write-Error ".env is missing. Run: Copy-Item .env.local.example .env, then set LLM_API_KEY."
}

Push-Location $BackendDir
try {
    & $Python run.py
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
