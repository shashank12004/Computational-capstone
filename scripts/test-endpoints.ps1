param([int]$Port = 8080)
$ErrorActionPreference = "Stop"
$base = "http://localhost:$Port"

Write-Host "Checking hello endpoint..."
Invoke-RestMethod "$base/api/hello" | ConvertTo-Json

Write-Host "Checking version endpoint..."
Invoke-RestMethod "$base/api/version" | ConvertTo-Json

Write-Host "Checking health endpoint..."
$health = Invoke-RestMethod "$base/api/health"
$health | ConvertTo-Json
if ($health.status -ne "UP") {
    throw "Application health is not UP"
}
Write-Host "All endpoint checks passed."
