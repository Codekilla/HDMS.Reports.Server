#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

Write-Host 'Enabling Windows features required by Docker Windows containers...' -ForegroundColor Cyan

Enable-WindowsOptionalFeature -Online -FeatureName Microsoft-Hyper-V-All -All -NoRestart
Enable-WindowsOptionalFeature -Online -FeatureName Containers -All -NoRestart
Enable-WindowsOptionalFeature -Online -FeatureName VirtualMachinePlatform -All -NoRestart

bcdedit /set hypervisorlaunchtype auto
if ($LASTEXITCODE -ne 0) {
    throw "Could not configure the Windows hypervisor boot setting (exit $LASTEXITCODE)."
}

Write-Host ''
Write-Host 'Required Windows features are enabled.' -ForegroundColor Green
Write-Host 'Restart Windows to activate the hypervisor, then start Docker Desktop.' -ForegroundColor Yellow
