[CmdletBinding()]
param(
    [int]$ParameterValue = 123,
    [string]$ImageName = 'hdms-reports-server:local'
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path $PSScriptRoot -Parent
$environmentPath = Join-Path $repoRoot '.env.container.local'
$outputPath = Join-Path $repoRoot 'container-sample.pdf'

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw 'Docker CLI was not found. Install/start Docker Desktop and open a new terminal.'
}
if (-not (Test-Path $environmentPath)) {
    throw "Run scripts\Enable-LocalContainerSql.ps1 as Administrator first."
}
if (-not (Test-Path (Join-Path $repoRoot 'installer\CRRuntime_64bit.msi'))) {
    throw 'installer\CRRuntime_64bit.msi is missing.'
}

$osType = docker info --format '{{.OSType}}'
if ($LASTEXITCODE -ne 0) { throw 'Docker Desktop is not running.' }
if ($osType -ne 'windows') {
    throw "Docker is using '$osType' containers. Switch Docker Desktop to Windows containers and retry."
}

Push-Location $repoRoot
try {
    dotnet publish .\src\ReportServer\ReportServer.csproj -c Release -o .\artifacts\publish
    if ($LASTEXITCODE -ne 0) { throw 'Host application publish failed.' }
} finally {
    Pop-Location
}

docker build -t $ImageName $repoRoot
if ($LASTEXITCODE -ne 0) { throw 'Docker image build failed.' }

$existingContainer = docker ps -aq --filter 'name=^hdms-reports-server-local$'
if ($existingContainer) {
    docker rm -f hdms-reports-server-local | Out-Null
}

# host.docker.internal is not consistently registered by the Windows daemon.
# Connect through the host side of Docker's internal NAT instead.
$hostAddress = Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias 'vEthernet (nat)' |
    Select-Object -ExpandProperty IPAddress -First 1
if (-not $hostAddress) { throw 'Could not determine the Docker NAT gateway address for SQL Server.' }

docker run -d --name hdms-reports-server-local -p 8080:8080 --env-file $environmentPath `
    -e "REPORTSERVER_SQL_SERVER=$hostAddress,14333" $ImageName | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Container startup failed.' }

try {
    $deadline = (Get-Date).AddMinutes(2)
    do {
        Start-Sleep -Seconds 2
        try { $health = Invoke-RestMethod 'http://localhost:8080/api/health' } catch { $health = $null }
    } while (-not $health -and (Get-Date) -lt $deadline)
    if (-not $health) {
        docker logs hdms-reports-server-local
        throw 'Container did not become healthy.'
    }

    $ready = Invoke-RestMethod 'http://localhost:8080/api/health/ready'
    $body = @{ parameterValue = $ParameterValue } | ConvertTo-Json
    Invoke-WebRequest -Uri 'http://localhost:8080/api/reports/sample/render' -Method Post `
        -ContentType 'application/json' -Body $body -OutFile $outputPath

    Write-Host "Container status: $($ready.status)"
    Write-Host "Rendered PDF: $outputPath"
} finally {
    $existingContainer = docker ps -aq --filter 'name=^hdms-reports-server-local$'
    if ($existingContainer) {
        docker rm -f hdms-reports-server-local | Out-Null
    }
}
