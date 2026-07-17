using System;
using System.Collections;
using System.IO;
using System.Linq;
using System.Reflection;

namespace ReportServer
{
    internal sealed class CrystalReportRenderer
    {
        // Crystal Reports for Visual Studio SP27+ retains assembly version
        // 13.0.4000.0. The full strong name is required when loading it from the GAC.
        private const string EngineAssembly =
            "CrystalDecisions.CrystalReports.Engine, Version=13.0.4000.0, Culture=neutral, PublicKeyToken=692fbea5521e1304";
        private const string SharedAssembly =
            "CrystalDecisions.Shared, Version=13.0.4000.0, Culture=neutral, PublicKeyToken=692fbea5521e1304";

        public static bool IsRuntimeInstalled => TryLoad(EngineAssembly) != null && TryLoad(SharedAssembly) != null;

        public byte[] Render(ReportDefinition definition, int parameterValue)
        {
            var engine = TryLoad(EngineAssembly);
            var shared = TryLoad(SharedAssembly);
            if (engine == null || shared == null)
                throw new CrystalRuntimeException("SAP Crystal Reports runtime for .NET Framework (x64) is not installed.");

            var reportPath = ResolveReportPath(definition.File);
            if (!File.Exists(reportPath))
                throw new FileNotFoundException("The configured report file was not found: " + reportPath);

            var reportType = engine.GetType("CrystalDecisions.CrystalReports.Engine.ReportDocument", true);
            var report = Activator.CreateInstance(reportType);
            try
            {
                reportType.GetMethod("Load", new[] { typeof(string) }).Invoke(report, new object[] { reportPath });

                ApplyDatabaseLogon(reportType, report, AppSettings.Current);
                reportType.GetMethod("SetParameterValue", new[] { typeof(string), typeof(object) })
                    .Invoke(report, new object[] { definition.IntegerParameter, parameterValue });

                var formatType = shared.GetType("CrystalDecisions.Shared.ExportFormatType", true);
                var pdf = Enum.Parse(formatType, "PortableDocFormat");
                var export = reportType.GetMethod("ExportToStream", new[] { formatType });
                using (var stream = (Stream)export.Invoke(report, new[] { pdf }))
                using (var memory = new MemoryStream())
                {
                    stream.CopyTo(memory);
                    return memory.ToArray();
                }
            }
            catch (TargetInvocationException exception) when (exception.InnerException != null)
            {
                throw new InvalidOperationException(exception.InnerException.Message, exception.InnerException);
            }
            finally
            {
                InvokeIfPresent(reportType, report, "Close");
                InvokeIfPresent(reportType, report, "Dispose");
            }
        }

        private static void ApplyDatabaseLogon(Type reportType, object report, AppSettings settings)
        {
            if (settings.IntegratedSecurity)
                return;

            var method = reportType.GetMethod("SetDatabaseLogon", new[]
            {
                typeof(string), typeof(string), typeof(string), typeof(string)
            });
            method.Invoke(report, new object[]
            {
                settings.SqlUser, settings.SqlPassword, settings.SqlServer, settings.Database
            });

            ApplyDataSourceConnections(reportType, report, settings);
            ApplyTableLogon(reportType, report, settings);

            var subreports = reportType.GetProperty("Subreports")?.GetValue(report) as IEnumerable;
            if (subreports == null)
                return;

            foreach (var subreport in subreports)
            {
                if (subreport != null)
                    ApplyTableLogon(subreport.GetType(), subreport, settings);
            }
        }

        private static void ApplyDataSourceConnections(Type reportType, object report, AppSettings settings)
        {
            var connections = reportType.GetProperty("DataSourceConnections")?.GetValue(report) as IEnumerable;
            if (connections == null)
                return;

            foreach (var connection in connections)
            {
                if (connection == null)
                    continue;

                var setConnection = connection.GetType().GetMethod("SetConnection", new[]
                {
                    typeof(string), typeof(string), typeof(string), typeof(string)
                });
                setConnection?.Invoke(connection, new object[]
                {
                    settings.SqlServer, settings.Database, settings.SqlUser, settings.SqlPassword
                });
            }
        }

        private static void ApplyTableLogon(Type reportType, object report, AppSettings settings)
        {
            var database = reportType.GetProperty("Database")?.GetValue(report);
            var tables = database?.GetType().GetProperty("Tables")?.GetValue(database) as IEnumerable;
            if (tables == null)
                return;

            foreach (var table in tables)
            {
                if (table == null)
                    continue;

                var tableType = table.GetType();
                var logonInfo = tableType.GetProperty("LogOnInfo")?.GetValue(table);
                var connectionInfo = logonInfo?.GetType().GetProperty("ConnectionInfo")?.GetValue(logonInfo);
                if (logonInfo == null || connectionInfo == null)
                    continue;

                SetProperty(connectionInfo, "ServerName", settings.SqlServer);
                SetProperty(connectionInfo, "DatabaseName", settings.Database);
                SetProperty(connectionInfo, "UserID", settings.SqlUser);
                SetProperty(connectionInfo, "Password", settings.SqlPassword);
                SetProperty(connectionInfo, "IntegratedSecurity", false);

                var applyLogon = tableType.GetMethods()
                    .FirstOrDefault(candidate => candidate.Name == "ApplyLogOnInfo" &&
                                                 candidate.GetParameters().Length == 1);
                applyLogon?.Invoke(table, new[] { logonInfo });
            }
        }

        private static void SetProperty(object instance, string name, object value)
        {
            var property = instance.GetType().GetProperty(name);
            if (property?.CanWrite == true)
                property.SetValue(instance, value);
        }

        private static string ResolveReportPath(string configuredPath)
        {
            if (string.IsNullOrWhiteSpace(configuredPath))
                throw new InvalidOperationException("The report has no configured file path.");
            return Path.IsPathRooted(configuredPath)
                ? configuredPath
                : Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, configuredPath));
        }

        private static Assembly TryLoad(string assemblyName)
        {
            try { return Assembly.Load(assemblyName); }
            catch { return null; }
        }

        private static void InvokeIfPresent(Type type, object instance, string methodName)
        {
            try { type.GetMethod(methodName, Type.EmptyTypes)?.Invoke(instance, null); }
            catch { }
        }
    }

    internal sealed class CrystalRuntimeException : Exception
    {
        public CrystalRuntimeException(string message) : base(message) { }
    }
}
