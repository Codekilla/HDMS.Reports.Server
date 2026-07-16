using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Http;

namespace ReportServer.Controllers
{
    [RoutePrefix("api/reports")]
    public sealed class ReportsController : ApiController
    {
        private static readonly SemaphoreSlim RenderSlots = new SemaphoreSlim(2, 2);

        [HttpGet, Route("")]
        public IHttpActionResult List()
        {
            return Ok(AppSettings.Current.Reports.Keys);
        }

        [HttpPost, Route("{reportId}/render")]
        public async Task<HttpResponseMessage> Render(string reportId, RenderReportRequest request)
        {
            if (request == null)
                return Request.CreateErrorResponse(HttpStatusCode.BadRequest, "A JSON request body is required.");

            if (!AppSettings.Current.Reports.TryGetValue(reportId, out var report))
                return Request.CreateErrorResponse(HttpStatusCode.NotFound, "Unknown report ID.");

            if (!await RenderSlots.WaitAsync(TimeSpan.FromSeconds(30)))
                return Request.CreateErrorResponse(HttpStatusCode.ServiceUnavailable, "The report server is busy. Try again shortly.");

            try
            {
                var bytes = await Task.Run(() => new CrystalReportRenderer().Render(report, request.ParameterValue));
                var response = Request.CreateResponse(HttpStatusCode.OK);
                response.Content = new ByteArrayContent(bytes);
                response.Content.Headers.ContentType = new MediaTypeHeaderValue("application/pdf");
                response.Content.Headers.ContentDisposition = new ContentDispositionHeaderValue("inline")
                {
                    FileName = SanitizeFileName(report.OutputFileName ?? reportId + ".pdf")
                };
                return response;
            }
            catch (FileNotFoundException exception)
            {
                return Request.CreateErrorResponse(HttpStatusCode.NotFound, exception.Message);
            }
            catch (CrystalRuntimeException exception)
            {
                return Request.CreateErrorResponse(HttpStatusCode.ServiceUnavailable, exception.Message);
            }
            catch (Exception exception)
            {
                return Request.CreateErrorResponse(HttpStatusCode.InternalServerError, "Report rendering failed: " + exception.Message);
            }
            finally
            {
                RenderSlots.Release();
            }
        }

        private static string SanitizeFileName(string value)
        {
            foreach (var character in Path.GetInvalidFileNameChars())
                value = value.Replace(character, '_');
            return value;
        }
    }

    public sealed class RenderReportRequest
    {
        public int ParameterValue { get; set; }
    }
}
