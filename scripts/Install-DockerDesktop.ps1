$ErrorActionPreference = 'Stop'

Write-Host 'Installing Docker Desktop through Windows Package Manager...' -ForegroundColor Cyan
winget install --exact --id Docker.DockerDesktop `
    --accept-package-agreements --accept-source-agreements

if ($LASTEXITCODE -ne 0) {
    throw "Docker Desktop installation failed with exit code $LASTEXITCODE."
}

Write-Host ''
Write-Host 'Docker Desktop installation completed.' -ForegroundColor Green
Write-Host 'Start Docker Desktop and select Windows containers.' -ForegroundColor Green
