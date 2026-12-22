# ============================================================================
# SmartOJT 1-Step Bootstrapper (Windows PowerShell 5.1 & PowerShell 7+)
# Usage:
#   curl.exe -fsSL https://raw.githubusercontent.com/SmartOJT/smartojt-docker/main/run.ps1 | iex
# ============================================================================

& {
    $ErrorActionPreference = "Stop"

    # Allow child .ps1 scripts in this session even when Windows ExecutionPolicy is Restricted
    try {
        Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force -ErrorAction SilentlyContinue
    } catch {}

    $orchestratorUrl    = if ($env:SMARTOJT_DOCKER_REPO)   { $env:SMARTOJT_DOCKER_REPO }   else { "https://github.com/SmartOJT/smartojt-docker.git" }
    $orchestratorBranch = if ($env:SMARTOJT_DOCKER_BRANCH) { $env:SMARTOJT_DOCKER_BRANCH } else { "main" }

    Write-Host "========================================================================" -ForegroundColor Cyan
    Write-Host "  SmartOJT One-Step Bootstrapper" -ForegroundColor Cyan
    Write-Host "========================================================================" -ForegroundColor Cyan

    # 1. Pre-flight check: git & docker CLI
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        throw "[ERROR] 'git' is not installed or not in PATH. Please install Git for Windows."
    }

    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        throw "[ERROR] 'docker' is not installed or not in PATH. Please install Docker Desktop."
    }

    cmd.exe /c "docker compose version >nul 2>nul"
    if ($LASTEXITCODE -ne 0) {
        throw "[ERROR] 'docker compose' v2 plugin is unavailable. Please update Docker Desktop."
    }

    # 2. Ensure Docker daemon is running (auto-start Docker Desktop if stopped)
    cmd.exe /c "docker info >nul 2>nul"
    if ($LASTEXITCODE -ne 0) {
        $dockerExe = Join-Path $env:ProgramFiles "Docker\Docker\Docker Desktop.exe"
        if (Test-Path $dockerExe) {
            Write-Host "[INFO] Docker Desktop is not running. Launching Docker Desktop automatically..." -ForegroundColor Yellow
            Start-Process -FilePath $dockerExe | Out-Null
        } else {
            throw "[ERROR] Docker daemon is not running. Please start Docker Desktop and re-run."
        }

        $waited = 0
        while ($true) {
            Start-Sleep -Seconds 3
            $waited += 3
            cmd.exe /c "docker info >nul 2>nul"
            if ($LASTEXITCODE -eq 0) { break }
            if ($waited -ge 90) {
                throw "[ERROR] Docker engine did not become ready within 90s. Please wait for Docker Desktop to finish starting and re-run."
            }
            Write-Host "  ... waiting for Docker engine (${waited}s)" -ForegroundColor DarkGray
        }
        Write-Host "[OK] Docker engine is ready." -ForegroundColor Green
    }

    # 3. Locate, clone, or update smartojt-docker without creating nested folders
    $targetDir = $null
    if ((Test-Path "docker-compose.yml") -and (Test-Path "up.ps1") -and (Test-Path ".git")) {
        $targetDir = (Get-Location).Path
    } elseif (Test-Path "smartojt-docker\.git") {
        $targetDir = (Resolve-Path "smartojt-docker").Path
    } elseif (Test-Path "smartojt-docker") {
        throw "[ERROR] '.\smartojt-docker' already exists as a non-Git folder. Please remove or rename it first."
    } else {
        Write-Host "[CLONE] Cloning smartojt-docker ($orchestratorBranch) ..." -ForegroundColor Green
        git clone -b $orchestratorBranch $orchestratorUrl "smartojt-docker"
        if ($LASTEXITCODE -ne 0) { throw "[ERROR] Failed to clone smartojt-docker." }
        $targetDir = (Resolve-Path "smartojt-docker").Path
    }

    Set-Location -Path $targetDir

    $dirty = git status --porcelain
    if (-not $dirty) {
        $currentBranch = (git rev-parse --abbrev-ref HEAD).Trim()
        if ($currentBranch -eq $orchestratorBranch) {
            Write-Host "[SYNC] Updating smartojt-docker ($orchestratorBranch) ..." -ForegroundColor Green
            git fetch origin $orchestratorBranch
            git pull --ff-only origin $orchestratorBranch
        } else {
            Write-Host "[KEEP BRANCH] smartojt-docker is on branch '$currentBranch' -> skipping self-pull." -ForegroundColor Yellow
        }
    } else {
        Write-Host "[KEEP LOCAL] smartojt-docker has local changes -> skipping self-pull." -ForegroundColor Yellow
    }

    # 4. Delegate to local up.ps1 (syncs 4 repos, runs docker compose, waits for gateway, prints /slash routes)
    & "$targetDir\up.ps1"
}
