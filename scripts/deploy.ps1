[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Image,
    [int]$Port = 8080,
    [switch]$SimulateFailure,
    [int]$HealthTimeoutSeconds = 45
)

$ErrorActionPreference = "Stop"
$current = "cloud-app-current"
$previous = "cloud-app-previous"
$failed = "cloud-app-failed"
$baseUrl = "http://localhost:$Port"

function Invoke-Docker {
    param([string[]]$DockerArgs)
    & docker @DockerArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Docker command failed: docker $($DockerArgs -join ' ')"
    }
}

function Test-AppHealthy {
    param([string]$Url, [int]$Timeout)
    $deadline = (Get-Date).AddSeconds($Timeout)
    while ((Get-Date) -lt $deadline) {
        try {
            $result = Invoke-RestMethod -Uri "$Url/api/health" -TimeoutSec 3
            if ($result.status -eq "UP") { return $true }
        } catch {
            # Container may still be starting, or endpoint may be unhealthy.
        }
        Start-Sleep -Seconds 2
    }
    return $false
}

Write-Host "Deploying image $Image to port $Port"

# Remove stale previous/failed containers from an earlier run.
& docker rm -f $previous 2>$null | Out-Null
& docker rm -f $failed 2>$null | Out-Null

# Preserve the currently deployed container as the rollback target.
$hadCurrent = $false
$existing = & docker ps -a --filter "name=^/$current$" --format "{{.Names}}"
if ($existing -contains $current) {
    Invoke-Docker -DockerArgs @("stop", $current)
    Invoke-Docker -DockerArgs @("rename", $current, $previous)
    $hadCurrent = $true
}

try {
    $runArgs = @(
        "run", "-d",
        "--name", $current,
        "--restart", "unless-stopped",
        "-p", "${Port}:8080",
        "-e", "APP_VERSION=$Image",
        "-e", "APP_HEALTH_FAIL=$($SimulateFailure.IsPresent.ToString().ToLower())",
        $Image
    )
    Invoke-Docker -DockerArgs $runArgs

    if (Test-AppHealthy -Url $baseUrl -Timeout $HealthTimeoutSeconds) {
        Write-Host "SUCCESS: New version is healthy at $baseUrl"
        if ($hadCurrent) {
            & docker rm -f $previous | Out-Null
        }
        exit 0
    }

    throw "New deployment did not become healthy within $HealthTimeoutSeconds seconds."
}
catch {
    Write-Host "Deployment error: $_" -ForegroundColor Red

    # Remove the failed candidate and restore the last stable container.
    & docker rm -f $current 2>$null | Out-Null

    if ($hadCurrent) {
        Write-Host "Rolling back to the previous stable container..."
        Invoke-Docker -DockerArgs @("rename", $previous, $current)
        Invoke-Docker -DockerArgs @("start", $current)

        if (Test-AppHealthy -Url $baseUrl -Timeout $HealthTimeoutSeconds) {
            Write-Host "ROLLBACK SUCCESS: Previous version is healthy."
        } else {
            Write-Error "Rollback container started but did not pass health check."
        }
    } else {
        Write-Error "No previous stable deployment existed to restore."
    }

    exit 1
}
