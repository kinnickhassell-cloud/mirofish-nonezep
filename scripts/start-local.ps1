param(
    [switch]$OpenBrowser,
    [int]$FrontendPort = 3000,
    [int]$BackendPort = 5001
)

$ErrorActionPreference = "Stop"

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$BackendDir = Join-Path $RepoRoot "backend"
$FrontendDir = Join-Path $RepoRoot "frontend"
$LogDir = Join-Path $RepoRoot "logs\local-start"
$PidFile = Join-Path $LogDir "pids.json"
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

$Started = [ordered]@{
    started_at = (Get-Date).ToString("s")
    ollama = $null
    backend = $null
    frontend = $null
}

function Test-Port {
    param([int]$Port)
    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $task = $client.ConnectAsync("127.0.0.1", $Port)
        if (-not $task.Wait(500)) { return $false }
        return $client.Connected
    } catch {
        return $false
    } finally {
        $client.Dispose()
    }
}

function Wait-Port {
    param(
        [int]$Port,
        [int]$TimeoutSeconds = 45
    )
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-Port -Port $Port) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

function Assert-Path {
    param([string]$Path, [string]$Message)
    if (-not (Test-Path $Path)) {
        throw $Message
    }
}

function Start-LoggedProcess {
    param(
        [string]$Name,
        [string]$FilePath,
        [string[]]$ArgumentList,
        [string]$WorkingDirectory
    )
    $stdout = Join-Path $LogDir "$Name.out.log"
    $stderr = Join-Path $LogDir "$Name.err.log"
    $process = Start-Process `
        -FilePath $FilePath `
        -ArgumentList $ArgumentList `
        -WorkingDirectory $WorkingDirectory `
        -PassThru `
        -WindowStyle Hidden `
        -RedirectStandardOutput $stdout `
        -RedirectStandardError $stderr
    return $process
}

function Test-DockerReady {
    cmd.exe /d /c 'docker version --format "{{.Server.Version}}" >nul 2>nul'
    return $LASTEXITCODE -eq 0
}

function Wait-DockerReady {
    param([int]$TimeoutSeconds = 240)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-DockerReady) { return $true }
        Start-Sleep -Seconds 2
    }
    return $false
}

function Ensure-DockerReady {
    if (Test-DockerReady) {
        Write-Host "[OK] Docker engine ready"
        return
    }

    $dockerDesktopExe = "C:\Program Files\Docker\Docker\Docker Desktop.exe"
    if (-not (Test-Path $dockerDesktopExe)) {
        throw "Docker engine is not running and Docker Desktop was not found at $dockerDesktopExe"
    }

    Write-Host "[START] Docker Desktop"
    Start-Process -FilePath $dockerDesktopExe -WindowStyle Minimized | Out-Null
    Write-Host "[WAIT] Docker engine"
    if (-not (Wait-DockerReady -TimeoutSeconds 240)) {
        throw "Docker Desktop did not become ready in 240 seconds. Open Docker Desktop and retry."
    }
    Write-Host "[OK] Docker engine ready"
}

Write-Host "MiroFish local startup"
Write-Host "Repo: $RepoRoot"

Assert-Path (Join-Path $RepoRoot ".env") ".env is missing. Run npm run setup:local first."
Assert-Path (Join-Path $BackendDir ".venv\Scripts\python.exe") "backend\.venv is missing. Run npm run setup:local first."
Assert-Path (Join-Path $RepoRoot "node_modules\concurrently") "root node_modules is missing. Run npm run setup:local first."
Assert-Path (Join-Path $FrontendDir "node_modules\vite") "frontend node_modules is missing. Run npm run setup:local first."

$env:OLLAMA_VULKAN = "1"
if (-not $env:OLLAMA_MODELS) {
    $env:OLLAMA_MODELS = "D:\OllamaModels"
}

if (Test-Port -Port 11434) {
    Write-Host "[OK] Ollama API already listening on 11434"
} else {
    Write-Host "[START] Ollama API"
    $ollama = Start-LoggedProcess -Name "ollama" -FilePath "ollama" -ArgumentList @("serve") -WorkingDirectory $RepoRoot
    $Started.ollama = $ollama.Id
    if (-not (Wait-Port -Port 11434 -TimeoutSeconds 60)) {
        throw "Ollama did not start. Check logs\local-start\ollama.err.log"
    }
}

try {
    $models = Invoke-RestMethod -Uri "http://127.0.0.1:11434/api/tags" -TimeoutSec 5
    $hasBge = @($models.models | Where-Object { $_.name -like "bge-m3*" }).Count -gt 0
    if ($hasBge) {
        Write-Host "[OK] Ollama bge-m3 embedding model found"
    } else {
        Write-Host "[WARN] Ollama bge-m3 not found. Run: ollama pull bge-m3"
    }
} catch {
    Write-Host "[WARN] Could not query Ollama models: $($_.Exception.Message)"
}

if ((Test-Port -Port 7474) -and (Test-Port -Port 7687)) {
    Write-Host "[OK] Neo4j already listening on 7474/7687"
} else {
    Ensure-DockerReady
    Write-Host "[START] Neo4j docker container"
    $dockerLog = Join-Path $LogDir "neo4j.log"
    Push-Location $RepoRoot
    try {
        $dockerCommand = "docker compose -f docker-compose.local.yml up -d neo4j > `"$dockerLog`" 2>&1"
        cmd.exe /d /c $dockerCommand
        $dockerExitCode = $LASTEXITCODE
        if ($dockerExitCode -ne 0) {
            throw "docker compose failed with exit code $dockerExitCode. Start Docker Desktop, then check logs\local-start\neo4j.log"
        }
    } finally {
        Pop-Location
    }
    if (-not (Wait-Port -Port 7687 -TimeoutSeconds 90)) {
        throw "Neo4j did not start. Start Docker Desktop and check logs\local-start\neo4j.log"
    }
}

if (Test-Port -Port $BackendPort) {
    Write-Host "[OK] Backend already listening on $BackendPort"
} else {
    Write-Host "[START] Backend on $BackendPort"
    $backend = Start-LoggedProcess `
        -Name "backend" `
        -FilePath (Join-Path $BackendDir ".venv\Scripts\python.exe") `
        -ArgumentList @("run.py") `
        -WorkingDirectory $BackendDir
    $Started.backend = $backend.Id
    if (-not (Wait-Port -Port $BackendPort -TimeoutSeconds 45)) {
        throw "Backend did not start. Check logs\local-start\backend.err.log"
    }
}

if (Test-Port -Port $FrontendPort) {
    Write-Host "[OK] Frontend already listening on $FrontendPort"
} else {
    Write-Host "[START] Frontend on $FrontendPort"
    $frontend = Start-LoggedProcess `
        -Name "frontend" `
        -FilePath "npm.cmd" `
        -ArgumentList @("run", "dev", "--", "--host", "127.0.0.1", "--port", "$FrontendPort", "--strictPort") `
        -WorkingDirectory $FrontendDir
    $Started.frontend = $frontend.Id
    if (-not (Wait-Port -Port $FrontendPort -TimeoutSeconds 45)) {
        throw "Frontend did not start. Check logs\local-start\frontend.err.log"
    }
}

$Started | ConvertTo-Json | Set-Content -Path $PidFile -Encoding UTF8

$url = "http://127.0.0.1:$FrontendPort"
$configUrl = "$url/config"
Write-Host ""
Write-Host "MiroFish is ready:"
Write-Host "  App:    $url"
Write-Host "  Config: $configUrl"
Write-Host "  Logs:   $LogDir"
Write-Host ""
Write-Host "Stop with: npm run stop:local"

if ($OpenBrowser) {
    Start-Process $url | Out-Null
}
