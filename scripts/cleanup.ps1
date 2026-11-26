Write-Host "Removing capstone containers..."
docker rm -f cloud-app-current cloud-app-previous cloud-app-failed 2>$null
Write-Host "Cleanup complete. Docker images are retained."
