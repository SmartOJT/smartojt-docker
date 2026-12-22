param(
    [switch]$ResetDb
)

Set-Location -Path $PSScriptRoot

if ($ResetDb) {
    Write-Host "[RESET] Stopping stack and removing MySQL/MQTT volumes (will re-seed from smartojt-docs on next up)..." -ForegroundColor Yellow
    docker compose down -v
} else {
    Write-Host "[DOWN] Stopping SmartOJT containers (preserving MySQL data)..." -ForegroundColor Cyan
    docker compose down
}
