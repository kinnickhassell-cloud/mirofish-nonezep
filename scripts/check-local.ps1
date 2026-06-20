$ErrorActionPreference = "Continue"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$BackendDir = Join-Path $RepoRoot "backend"

function Write-Check {
    param([string]$Name, [bool]$Ok, [string]$Detail)
    $status = if ($Ok) { "OK" } else { "MISSING" }
    Write-Host ("[{0}] {1} - {2}" -f $status, $Name, $Detail)
}

$nodeVersion = (& node -v 2>$null)
Write-Check "Node.js" ($LASTEXITCODE -eq 0) $nodeVersion

$npmVersion = (& npm -v 2>$null)
Write-Check "npm" ($LASTEXITCODE -eq 0) $npmVersion

$mainPython = Join-Path $BackendDir ".venv\Scripts\python.exe"
if (Test-Path $mainPython) {
    $version = (& $mainPython --version 2>$null)
    Write-Check "backend/.venv" $true $version
} else {
    Write-Check "backend/.venv" $false "run npm run setup:backend"
}

$simPython = Join-Path $BackendDir ".venv-simulation\Scripts\python.exe"
if (Test-Path $simPython) {
    $version = (& $simPython --version 2>$null)
    Write-Check "backend/.venv-simulation" $true $version
} else {
    Write-Check "backend/.venv-simulation" $false "run npm run setup:local"
}

$envFile = Join-Path $RepoRoot ".env"
Write-Check ".env" (Test-Path $envFile) "required for backend config"

try {
    $dockerVersion = (& docker version --format "{{.Server.Version}}" 2>$null)
    Write-Check "Docker Linux engine" ($LASTEXITCODE -eq 0) $dockerVersion
} catch {
    Write-Check "Docker Linux engine" $false "start Docker Desktop"
}

try {
    $neo4j = Test-NetConnection -ComputerName 127.0.0.1 -Port 7687 -InformationLevel Quiet
    Write-Check "Neo4j bolt://localhost:7687" $neo4j "docker compose -f docker-compose.local.yml up -d neo4j"
} catch {
    Write-Check "Neo4j bolt://localhost:7687" $false "docker compose -f docker-compose.local.yml up -d neo4j"
}
