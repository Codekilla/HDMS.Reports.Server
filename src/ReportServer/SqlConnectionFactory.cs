using System.Data.SqlClient;

namespace ReportServer
{
    internal static class SqlConnectionFactory
    {
        public static string Create(AppSettings settings)
        {
            var builder = new SqlConnectionStringBuilder
            {
                DataSource = settings.SqlServer,
                InitialCatalog = settings.Database,
                IntegratedSecurity = settings.IntegratedSecurity,
                Encrypt = true,
                TrustServerCertificate = true,
                ConnectTimeout = 10,
                ApplicationName = "ReportServer"
            };
            if (!settings.IntegratedSecurity)
            {
                builder.UserID = settings.SqlUser;
                builder.Password = settings.SqlPassword;
            }
            return builder.ConnectionString;
        }
    }
}
