using System;
using System.Data.SqlClient;
using System.Reflection;
using System.Web.Http;

namespace ReportServer.Controllers
{
    [RoutePrefix("api/health")]
    public sealed class HealthController : ApiController
    {
        [HttpGet, Route("")]
        public IHttpActionResult Get()
        {
            return Ok(new
            {
                status = "ok",
                crystalRuntimeInstalled = CrystalReportRenderer.IsRuntimeInstalled,
                utc = DateTime.UtcNow
            });
        }

        [HttpGet, Route("ready")]
        public IHttpActionResult Ready()
        {
            try
            {
                using (var connection = new SqlConnection(SqlConnectionFactory.Create(AppSettings.Current)))
                using (var command = new SqlCommand("SELECT 1", connection))
                {
                    connection.Open();
                    command.ExecuteScalar();
                }

                if (!CrystalReportRenderer.IsRuntimeInstalled)
                    return Content(System.Net.HttpStatusCode.ServiceUnavailable,
                        new { status = "not-ready", reason = "SAP Crystal Reports runtime is not installed." });

                return Ok(new { status = "ready" });
            }
            catch (Exception exception)
            {
                return Content(System.Net.HttpStatusCode.ServiceUnavailable,
                    new { status = "not-ready", reason = exception.Message });
            }
        }
    }
}
