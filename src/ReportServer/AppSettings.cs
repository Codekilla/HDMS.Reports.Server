using System;
using System.Collections.Generic;
using System.IO;
using Newtonsoft.Json;

namespace ReportServer
{
    public sealed class AppSettings
    {
        public string ListenUrl { get; set; } = "http://localhost:8080";
        public string SqlServer { get; set; } = @".\SEANSANDBOXSQL";
        public string Database { get; set; } = "HHSQLDB";
        public bool IntegratedSecurity { get; set; } = true;
        public string SqlUser { get; set; } = "";
        public string SqlPassword { get; set; } = "";
        public Dictionary<string, ReportDefinition> Reports { get; set; } =
            new Dictionary<string, ReportDefinition>(StringComparer.OrdinalIgnoreCase);

        public static AppSettings Load()
        {
            var path = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "appsettings.json");
            var settings = File.Exists(path)
                ? JsonConvert.DeserializeObject<AppSettings>(File.ReadAllText(path)) ?? new AppSettings()
                : new AppSettings();

            settings.ListenUrl = ReadEnvironment("REPORTSERVER_LISTEN_URL", settings.ListenUrl);
            settings.SqlServer = ReadEnvironment("REPORTSERVER_SQL_SERVER", settings.SqlServer);
            settings.Database = ReadEnvironment("REPORTSERVER_SQL_DATABASE", settings.Database);
            settings.SqlUser = ReadEnvironment("REPORTSERVER_SQL_USER", settings.SqlUser);
            settings.SqlPassword = ReadEnvironment("REPORTSERVER_SQL_PASSWORD", settings.SqlPassword);
            if (bool.TryParse(Environment.GetEnvironmentVariable("REPORTSERVER_SQL_INTEGRATED_SECURITY"), out var integrated))
                settings.IntegratedSecurity = integrated;

            Current = settings;
            return settings;
        }

        public static AppSettings Current { get; private set; } = Load();

        private static string ReadEnvironment(string name, string fallback)
        {
            var value = Environment.GetEnvironmentVariable(name);
            return string.IsNullOrWhiteSpace(value) ? fallback : value;
        }
    }

    public sealed class ReportDefinition
    {
        public string File { get; set; }
        public string IntegerParameter { get; set; }
        public string OutputFileName { get; set; }
    }
}
