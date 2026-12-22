param(
    [switch]$InfraOnly,
    [switch]$SkipGitSync,
    [switch]$NoBuild
)

$ErrorActionPreference = "Stop"
Set-Location -Path $PSScriptRoot

# 1. Ensure .env exists
if (-not (Test-Path ".env")) {
    Copy-Item ".env.example" ".env"
    Write-Host "[INIT] Created .env from .env.example" -ForegroundColor Cyan
}

# Load .env key-values
$envMap = @{}
Get-Content ".env" | ForEach-Object {
    $line = $_.Trim()
    if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
        $parts = $line.Split("=", 2)
        $envMap[$parts[0].Trim()] = $parts[1].Trim()
    }
}

$orgUrl     = if ($envMap["GITHUB_ORG_URL"])  { $envMap["GITHUB_ORG_URL"] }  else { "https://github.com/SmartOJT" }
$beBranch   = if ($envMap["BE_BRANCH"])       { $envMap["BE_BRANCH"] }       else { "main" }
$feBranch   = if ($envMap["FE_BRANCH"])       { $envMap["FE_BRANCH"] }       else { "main" }
$iotBranch  = if ($envMap["IOT_BRANCH"])      { $envMap["IOT_BRANCH"] }      else { "main" }
$docsBranch = if ($envMap["DOCS_BRANCH"])     { $envMap["DOCS_BRANCH"] }     else { "main" }
$gwPort     = if ($envMap["GATEWAY_PORT"])    { $envMap["GATEWAY_PORT"] }    else { "8080" }
$dbPort     = if ($envMap["MYSQL_HOST_PORT"]) { $envMap["MYSQL_HOST_PORT"] } else { "3307" }
$dbName     = if ($envMap["MYSQL_DATABASE"])  { $envMap["MYSQL_DATABASE"] }  else { "smartojt" }
$mqttPort   = if ($envMap["MQTT_TCP_PORT"])   { $envMap["MQTT_TCP_PORT"] }   else { "1883" }
$mqttWsPort = if ($envMap["MQTT_WS_PORT"])    { $envMap["MQTT_WS_PORT"] }    else { "9001" }

$repos = @(
    @{ Name = "smartojt-docs"; Branch = $docsBranch },
    @{ Name = "smartojt-be";   Branch = $beBranch   },
    @{ Name = "smartojt-fe";   Branch = $feBranch   },
    @{ Name = "smartojt-iot";  Branch = $iotBranch  }
)

# 2. Clone or fast-forward pull all 4 repositories into the same directory
if (-not $SkipGitSync) {
    Write-Host "`n=== [1/3] Syncing 4 SmartOJT Repositories ===" -ForegroundColor Cyan
    foreach ($r in $repos) {
        $name   = $r.Name
        $branch = $r.Branch
        $url    = "$orgUrl/$name.git"

        if (-not (Test-Path "$name\.git")) {
            Write-Host "[CLONE] $name (branch: $branch) ..." -ForegroundColor Green
            git clone -b $branch $url $name
            if ($LASTEXITCODE -ne 0) { throw "[ERROR] Failed to clone $name (branch '$branch')." }
        } else {
            $dirty = git -C $name status --porcelain
            if ($dirty) {
                Write-Host "[KEEP LOCAL] $name has uncommitted changes -> building with your local edits." -ForegroundColor Yellow
            } else {
                $curBranch = (git -C $name rev-parse --abbrev-ref HEAD).Trim()
                if ($curBranch -eq $branch) {
                    Write-Host "[PULL] $name (branch: $branch) ..." -ForegroundColor Green
                    git -C $name fetch origin $branch
                    git -C $name pull --ff-only origin $branch
                } else {
                    Write-Host "[KEEP BRANCH] $name is checked out on '$curBranch' (env default: '$branch') -> keeping '$curBranch'." -ForegroundColor Yellow
                }
            }
        }
    }
}

# 3. Compose services
Write-Host "`n=== [2/3] Composing SmartOJT Docker Services ===" -ForegroundColor Cyan
$buildFlag = if ($NoBuild) { @() } else { @("--build") }

if ($InfraOnly) {
    Write-Host "[MODE] InfraOnly (MySQL 8.0 UTC + Mosquitto MQTT + Adminer + Gateway)" -ForegroundColor Magenta
    docker compose up -d mysql mosquitto adminer gateway
    if ($LASTEXITCODE -ne 0) { throw "[ERROR] docker compose failed." }
} else {
    $hasCsproj = (Get-ChildItem -Path "smartojt-be" -Recurse -Filter "*.csproj" -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0
    $hasFePkg  = Test-Path "smartojt-fe\package.json"

    $services = @("mysql", "mosquitto", "adminer", "gateway")
    if ($hasFePkg) {
        $services += "smartojt-fe"
    } else {
        Write-Host "[WARN] smartojt-fe/package.json not found -> skipping smartojt-fe container." -ForegroundColor Yellow
    }

    if ($hasCsproj) {
        $services += "smartojt-be"
    } else {
        Write-Host "[WARN] smartojt-be has no .csproj on current branch -> skipping smartojt-be container." -ForegroundColor Yellow
    }

    docker compose up -d @buildFlag @services
    if ($LASTEXITCODE -ne 0) { throw "[ERROR] docker compose failed." }
}

# 4. Wait for Unified Gateway health endpoint
$baseUrl = "http://localhost:$gwPort"
Write-Host "`n=== [3/3] Verifying Gateway Readiness ($baseUrl/health) ===" -ForegroundColor Cyan
for ($i = 1; $i -le 15; $i++) {
    try {
        $resp = Invoke-WebRequest -Uri "$baseUrl/health" -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
        if ($resp.StatusCode -eq 200) { break }
    } catch {
        Start-Sleep -Seconds 1
    }
}

# 5. Print unified /slash directory
$workspacePath = (Get-Location).Path
Write-Host ""
Write-Host "========================================================================" -ForegroundColor Green
Write-Host "  SmartOJT Stack Ready!  Gateway: $baseUrl" -ForegroundColor Green
Write-Host "  Workspace Directory :  $workspacePath" -ForegroundColor Green
Write-Host "========================================================================" -ForegroundColor Green
Write-Host ("  /          -> Frontend Web App (React + Vite)   {0}/"        -f $baseUrl)
Write-Host ("  /api       -> Backend REST API (.NET 10)        {0}/api"     -f $baseUrl)
Write-Host ("  /swagger   -> Swagger UI (API Docs & Test)      {0}/swagger" -f $baseUrl)
Write-Host ("  /hubs      -> SignalR Real-time WebSocket Hubs  {0}/hubs"    -f $baseUrl)
Write-Host ("  /db        -> Adminer MySQL 8.0 Web Console     {0}/db"      -f $baseUrl)
Write-Host ("  /health    -> Nginx Gateway Health Check        {0}/health"  -f $baseUrl)
Write-Host "------------------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host ("  MySQL 8.0 (UTC) : localhost:{0}  (DB: {1} | User: root)" -f $dbPort, $dbName)
Write-Host ("  MQTT Broker     : mqtt://localhost:{0}  (WebSocket: ws://localhost:{1})" -f $mqttPort, $mqttWsPort)
Write-Host "  Synced Projects : ./smartojt-fe | ./smartojt-be | ./smartojt-iot | ./smartojt-docs"
Write-Host "========================================================================" -ForegroundColor Green
