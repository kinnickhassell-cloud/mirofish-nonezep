$ErrorActionPreference = "Continue"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$LogDir = Join-Path $RepoRoot "logs\local-start"
$PidFile = Join-Path $LogDir "pids.json"

if (-not (Test-Path $PidFile)) {
    Write-Host "No local-start PID file found: $PidFile"
    Write-Host "If services are still running, stop them manually or close their owning process."
    exit 0
}

$state = Get-Content -Raw $PidFile | ConvertFrom-Json
$names = @("frontend", "backend", "ollama")

foreach ($name in $names) {
    $pidValue = $state.$name
    if (-not $pidValue) {
        continue
    }

    $proc = Get-Process -Id $pidValue -ErrorAction SilentlyContinue
    if ($proc) {
        Write-Host "[STOP] $name PID $pidValue"
        Stop-Process -Id $pidValue -Force
    } else {
        Write-Host "[OK] $name PID $pidValue is not running"
    }
}

Remove-Item -LiteralPath $PidFile -Force -ErrorAction SilentlyContinue
Write-Host "Stopped processes started by scripts/start-local.ps1."
Write-Host "Neo4j is left running. Stop it with: docker compose -f docker-compose.local.yml stop neo4j"
