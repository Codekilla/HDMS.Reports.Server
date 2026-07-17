# escape=`
ARG CRYSTAL_RUNTIME_MSI=CRRuntime_64bit.msi

# Crystal Reports is not compatible with Server Core (SAP KBA 3026597).
# The Windows Server image includes .NET Framework 4.8 and the full Windows API set.
FROM mcr.microsoft.com/windows/server:ltsc2022
SHELL ["powershell", "-NoLogo", "-NoProfile", "-Command", "$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue';"]
ARG CRYSTAL_RUNTIME_MSI
WORKDIR C:\install
COPY installer\vc_redist.x64.exe C:\install\vc_redist.x64.exe
COPY installer\vc_redist.x86.exe C:\install\vc_redist.x86.exe
RUN $x64 = Start-Process C:\install\vc_redist.x64.exe -ArgumentList '/install','/quiet','/norestart' -Wait -PassThru; `
    $x86 = Start-Process C:\install\vc_redist.x86.exe -ArgumentList '/install','/quiet','/norestart' -Wait -PassThru; `
    if ($x64.ExitCode -notin 0,3010) { throw ('VC++ x64 install failed with exit code {0}' -f $x64.ExitCode) }; `
    if ($x86.ExitCode -notin 0,3010) { throw ('VC++ x86 install failed with exit code {0}' -f $x86.ExitCode) }; `
    Remove-Item C:\install\vc_redist.x64.exe,C:\install\vc_redist.x86.exe
COPY installer\msoledbsql18.msi C:\install\msoledbsql18.msi
RUN $installer = Start-Process msiexec.exe `
        -ArgumentList '/i','C:\install\msoledbsql18.msi','/qn','/norestart','IACCEPTMSOLEDBSQLLICENSETERMS=YES','/l*v','C:\install\msoledbsql18.log' `
        -Wait -PassThru; `
    if ($installer.ExitCode -notin 0,3010) { `
        Get-Content C:\install\msoledbsql18.log -Tail 200; `
        throw ('Microsoft OLE DB Driver 18 install failed with exit code {0}' -f $installer.ExitCode); `
    }; `
    Remove-Item C:\install\msoledbsql18.msi
COPY installer\${CRYSTAL_RUNTIME_MSI} C:\install\crystal-runtime.msi
RUN $installer = Start-Process msiexec.exe `
        -ArgumentList '/i','C:\install\crystal-runtime.msi','/qn','/norestart','/l*v','C:\install\crystal-runtime.log' `
        -Wait -PassThru; `
    if ($installer.ExitCode -ne 0) { `
        Get-Content C:\install\crystal-runtime.log -Tail 200; `
        throw ('Crystal runtime MSI failed with exit code {0}' -f $installer.ExitCode); `
    }; `
    Remove-Item C:\install\crystal-runtime.msi
WORKDIR C:\app
COPY artifacts\publish\ .
ENV REPORTSERVER_LISTEN_URL=http://+:8080
EXPOSE 8080
ENTRYPOINT ["C:\\app\\ReportServer.exe"]
