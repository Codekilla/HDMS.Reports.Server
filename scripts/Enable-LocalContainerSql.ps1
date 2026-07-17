#Requires -RunAsAdministrator
[CmdletBinding()]
param(
    [string]$InstanceName = 'SEANSANDBOXSQL',
    [string]$Database = 'HHSQLDB',
    [int]$Port = 14333,
    [string]$LoginName = 'reportserver_local'
)

$ErrorActionPreference = 'Stop'
$instanceKey = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\Instance Names\SQL').$InstanceName
if (-not $instanceKey) {
    throw "SQL instance '$InstanceName' was not found."
}

$tcpRoot = "HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\$instanceKey\MSSQLServer\SuperSocketNetLib\Tcp"
$ipAll = Join-Path $tcpRoot 'IPAll'
Set-ItemProperty -Path $tcpRoot -Name Enabled -Value 1
Set-ItemProperty -Path $ipAll -Name TcpDynamicPorts -Value ''
Set-ItemProperty -Path $ipAll -Name TcpPort -Value ([string]$Port)

$firewallName = "ReportServer SQL $InstanceName TCP $Port"
Get-NetFirewallRule -DisplayName $firewallName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
$dockerNat = Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias 'vEthernet (nat)' -ErrorAction Stop |
    Select-Object -First 1
$networkBytes = [Net.IPAddress]::Parse($dockerNat.IPAddress).GetAddressBytes()
$maskBytes = for ($i = 0; $i -lt 4; $i++) {
    $remaining = $dockerNat.PrefixLength - ($i * 8)
    if ($remaining -ge 8) { 255 } elseif ($remaining -le 0) { 0 } else { 256 - [math]::Pow(2, 8 - $remaining) }
}
$networkAddressBytes = for ($i = 0; $i -lt 4; $i++) { $networkBytes[$i] -band $maskBytes[$i] }
$dockerSubnet = "$([Net.IPAddress]::new([byte[]]$networkAddressBytes))/$($dockerNat.PrefixLength)"
New-NetFirewallRule -DisplayName $firewallName -Direction Inbound -Protocol TCP -LocalPort $Port `
    -Action Allow -Profile Any -InterfaceAlias 'vEthernet (nat)' -RemoteAddress $dockerSubnet | Out-Null

Restart-Service "MSSQL`$$InstanceName" -Force
$service = Get-Service "MSSQL`$$InstanceName"
$service.WaitForStatus('Running', [TimeSpan]::FromSeconds(30))

$passwordBytes = New-Object byte[] 30
$random = [Security.Cryptography.RandomNumberGenerator]::Create()
try {
    $random.GetBytes($passwordBytes)
} finally {
    $random.Dispose()
}
$password = [Convert]::ToBase64String($passwordBytes).Replace('+','A').Replace('/','B') + '!a9'

$masterConnection = [Data.SqlClient.SqlConnection]::new(
    "Server=.\$InstanceName;Database=master;Integrated Security=true;Encrypt=true;TrustServerCertificate=true")
try {
    $masterConnection.Open()
    $command = $masterConnection.CreateCommand()
    $escapedPassword = $password.Replace("'", "''")
    $escapedLogin = $LoginName.Replace(']', ']]')
    $command.CommandText = @"
IF SUSER_ID(N'$($LoginName.Replace("'", "''"))') IS NULL
    CREATE LOGIN [$escapedLogin] WITH PASSWORD = N'$escapedPassword', CHECK_POLICY = ON;
ELSE
    ALTER LOGIN [$escapedLogin] WITH PASSWORD = N'$escapedPassword';
"@
    [void]$command.ExecuteNonQuery()
} finally {
    $masterConnection.Dispose()
}

$databaseConnection = [Data.SqlClient.SqlConnection]::new(
    "Server=.\$InstanceName;Database=$Database;Integrated Security=true;Encrypt=true;TrustServerCertificate=true")
try {
    $databaseConnection.Open()
    $command = $databaseConnection.CreateCommand()
    $escapedLogin = $LoginName.Replace(']', ']]')
    $command.CommandText = @"
IF USER_ID(N'$($LoginName.Replace("'", "''"))') IS NULL
    CREATE USER [$escapedLogin] FOR LOGIN [$escapedLogin];
IF IS_ROLEMEMBER(N'db_datareader', N'$($LoginName.Replace("'", "''"))') <> 1
    ALTER ROLE db_datareader ADD MEMBER [$escapedLogin];
"@
    [void]$command.ExecuteNonQuery()
} finally {
    $databaseConnection.Dispose()
}

$repoRoot = Split-Path $PSScriptRoot -Parent
$environmentPath = Join-Path $repoRoot '.env.container.local'
@(
    "REPORTSERVER_SQL_SERVER=host.docker.internal,$Port"
    "REPORTSERVER_SQL_DATABASE=$Database"
    'REPORTSERVER_SQL_INTEGRATED_SECURITY=false'
    "REPORTSERVER_SQL_USER=$LoginName"
    "REPORTSERVER_SQL_PASSWORD=$password"
) | Set-Content -LiteralPath $environmentPath -Encoding ascii

Write-Host "SQL TCP is listening on port $Port."
Write-Host "Firewall access is restricted to Docker NAT subnet $dockerSubnet."
Write-Host "Created restricted login '$LoginName' with db_datareader in '$Database'."
Write-Host "Container settings were saved to $environmentPath (ignored by Git)."
