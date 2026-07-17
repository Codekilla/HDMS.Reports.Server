# Report Server milestone 1

A Windows-only .NET Framework 4.8 HTTP service that renders an allow-listed Crystal report to PDF.

## Configure the report

1. Copy a report to `src/ReportServer/reports/SampleReport.rpt`.
2. Ensure it has an integer parameter named `RecordId`, or edit `appsettings.json`.
3. The report should target SQL Server `SEANSANDBOXSQL` and database `HHSQLDB`.

The default local configuration uses Windows integrated authentication and `.` as the host:

    .\SEANSANDBOXSQL

## Run directly on Windows

Install the matching x64 SAP Crystal Reports runtime, then:

```powershell
dotnet restore .\ReportServer.sln
dotnet run --project .\src\ReportServer\ReportServer.csproj
```

Test the API:

```powershell
Invoke-RestMethod http://localhost:8080/api/health
Invoke-RestMethod http://localhost:8080/api/reports

$body = @{ parameterValue = 123 } | ConvertTo-Json
Invoke-WebRequest `
  -Uri http://localhost:8080/api/reports/sample/render `
  -Method Post -ContentType application/json -Body $body `
  -OutFile sample.pdf
```

`GET /api/health/ready` checks both SQL connectivity and Crystal runtime availability.

## Build the Windows container

Copy the SAP x64 runtime MSI to `installer/CRRuntime_64bit.msi`, switch Docker Desktop to Windows containers, and run:

```powershell
docker build -t report-server:milestone1 .
```

`localhost` and `.` inside a container refer to the container itself. To reach the named SQL instance on the Docker host, first enable TCP/IP for the SQL instance and SQL Browser or assign a fixed TCP port. For a named-instance test:

```powershell
docker run --rm -p 8080:8080 `
  -e REPORTSERVER_SQL_SERVER='host.docker.internal\SEANSANDBOXSQL' `
  -e REPORTSERVER_SQL_INTEGRATED_SECURITY=false `
  -e REPORTSERVER_SQL_USER='report_user' `
  -e REPORTSERVER_SQL_PASSWORD='<secret>' `
  report-server:milestone1
```

Windows integrated authentication from an isolated container is not automatically the desktop user's identity. SQL authentication is the simplest local container test. For Azure, point `REPORTSERVER_SQL_SERVER` at a network-reachable SQL Server and put credentials in App Service settings or Key Vault references.

### Automated local container test

After Docker Desktop is installed and switched to Windows containers, run the one-time SQL setup from an elevated PowerShell:

```powershell
cd C:\Users\SeanB\source\repos\ReportServer
.\scripts\Enable-LocalContainerSql.ps1
```

This enables TCP on port 14333, restarts only `SEANSANDBOXSQL`, opens a private-profile firewall rule, and creates a randomly-passworded `reportserver_local` login with only `db_datareader` membership in `HHSQLDB`. Its local environment file is ignored by Git.

Then run the build and end-to-end PDF test from a normal PowerShell:

```powershell
.\scripts\Test-WindowsContainer.ps1 -ParameterValue 123
```

The test script publishes the .NET Framework application on the host before building the image. NuGet access is therefore not required from inside the Windows container.
For local SQL access, it uses the host side of Docker's internal NAT because `host.docker.internal` is not consistently registered by the Windows Docker daemon. The firewall rule is restricted to that NAT interface and subnet, so SQL is not opened on the public Wi-Fi interface.

## API safety

Clients select a configured report ID and provide only its parameter value. The API does not accept uploaded `.rpt` files, SQL text, filesystem paths, or connection strings. Rendering is limited to two concurrent jobs per process and waits up to 30 seconds for a slot.
