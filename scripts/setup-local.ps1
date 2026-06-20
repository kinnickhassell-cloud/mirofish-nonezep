param(
    [string]$Python = "",
    [switch]$SkipNode,
    [switch]$SkipSimulation
)

$ErrorActionPreference = "Stop"
$env:PYTHONUTF8 = "1"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$BackendDir = Join-Path $RepoRoot "backend"
$FrontendDir = Join-Path $RepoRoot "frontend"

function Get-Python311 {
    param([string]$Preferred)

    $candidates = @()
    if ($Preferred) {
        $candidates += $Preferred
    }

    try {
        $pyPath = & py -3.11 -c "import sys; print(sys.executable)" 2>$null
        if ($LASTEXITCODE -eq 0 -and $pyPath) {
            $candidates += $pyPath.Trim()
        }
    } catch {}

    try {
        $candidates += where.exe python 2>$null
    } catch {}

    $localPython = Join-Path $env:LOCALAPPDATA "Programs\Python\Python311\python.exe"
    $candidates += $localPython

    foreach ($candidate in $candidates | Where-Object { $_ } | Select-Object -Unique) {
        if (-not (Test-Path $candidate)) {
            continue
        }

        $version = & $candidate -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')" 2>$null
        if ($LASTEXITCODE -eq 0 -and $version.Trim() -eq "3.11") {
            return (Resolve-Path $candidate).Path
        }
    }

    throw "Python 3.11 not found. Install Python 3.11 or pass -Python C:\path\to\python.exe."
}

$Python311 = Get-Python311 -Preferred $Python
Write-Host "Using Python 3.11: $Python311"

$EnvFile = Join-Path $RepoRoot ".env"
$LocalEnvExample = Join-Path $RepoRoot ".env.local.example"
if (-not (Test-Path $EnvFile)) {
    Copy-Item $LocalEnvExample $EnvFile
    Write-Host "Created .env from .env.local.example. Fill in LLM_API_KEY before using graph features."
}

if (-not $SkipNode) {
    $NpmCache = Join-Path $RepoRoot ".npm-cache"
    Push-Location $RepoRoot
    try {
        npm install --cache $NpmCache
    } finally {
        Pop-Location
    }

    Push-Location $FrontendDir
    try {
        npm install --cache $NpmCache
    } finally {
        Pop-Location
    }
}

$MainVenvPython = Join-Path $BackendDir ".venv\Scripts\python.exe"
if (-not (Test-Path $MainVenvPython)) {
    & $Python311 -m venv (Join-Path $BackendDir ".venv")
}
& $MainVenvPython -m pip install --upgrade pip
& $MainVenvPython -m pip install -r (Join-Path $BackendDir "requirements-graphiti.txt")

if (-not $SkipSimulation) {
    $SimVenvPython = Join-Path $BackendDir ".venv-simulation\Scripts\python.exe"
    if (-not (Test-Path $SimVenvPython)) {
        & $Python311 -m venv (Join-Path $BackendDir ".venv-simulation")
    }
    & $SimVenvPython -m pip install --upgrade pip
    & $SimVenvPython -m pip install camel-oasis==0.2.5 camel-ai==0.2.78 openai python-dotenv
}

Write-Host ""
Write-Host "Local setup finished."
Write-Host "Next:"
Write-Host "  1. Edit .env and set LLM_API_KEY."
Write-Host "  2. Start Docker Desktop Linux engine, then run: docker compose -f docker-compose.local.yml up -d neo4j"
Write-Host "  3. Run: npm run dev"
