# escape=`
ARG CRYSTAL_RUNTIME_MSI=CRRuntime_64bit.msi

FROM mcr.microsoft.com/dotnet/framework/sdk:4.8-windowsservercore-ltsc2022 AS build
WORKDIR C:\src
COPY . .
RUN dotnet restore .\ReportServer.sln
RUN dotnet publish .\src\ReportServer\ReportServer.csproj -c Release -o C:\out --no-restore

FROM mcr.microsoft.com/dotnet/framework/runtime:4.8-windowsservercore-ltsc2022
SHELL ["powershell", "-NoLogo", "-NoProfile", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
ARG CRYSTAL_RUNTIME_MSI
WORKDIR C:\install
COPY installer\${CRYSTAL_RUNTIME_MSI} C:\install\crystal-runtime.msi
RUN Start-Process msiexec.exe -ArgumentList '/i','C:\install\crystal-runtime.msi','/qn','/norestart' -Wait; `
    Remove-Item C:\install\crystal-runtime.msi
WORKDIR C:\app
COPY --from=build C:\out\ .
ENV REPORTSERVER_LISTEN_URL=http://+:8080
EXPOSE 8080
ENTRYPOINT ["C:\app\ReportServer.exe"]
