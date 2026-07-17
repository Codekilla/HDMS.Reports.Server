#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$settingsPath = 'C:\ProgramData\DockerDesktop\install-settings.json'
if (-not (Test-Path $settingsPath)) {
    throw "Docker installation settings were not found at $settingsPath."
}

$settings = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json
$settings.noWindowsContainers = $false
$settings | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $settingsPath -Encoding utf8

Set-Service -Name 'com.docker.service' -StartupType Automatic
Start-Service -Name 'com.docker.service'

Write-Host 'Docker Windows-container integration is enabled.' -ForegroundColor Green
Write-Host 'Quit and restart Docker Desktop, then switch to Windows containers.' -ForegroundColor Yellow
