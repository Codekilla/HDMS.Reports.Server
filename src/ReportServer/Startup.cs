using System.Web.Http;
using Newtonsoft.Json.Serialization;
using Owin;

namespace ReportServer
{
    public sealed class Startup
    {
        public void Configuration(IAppBuilder app)
        {
            var configuration = new HttpConfiguration();
            configuration.MapHttpAttributeRoutes();
            configuration.Formatters.JsonFormatter.SerializerSettings.ContractResolver =
                new CamelCasePropertyNamesContractResolver();
            configuration.Formatters.Remove(configuration.Formatters.XmlFormatter);
            configuration.EnsureInitialized();
            app.UseWebApi(configuration);
        }
    }
}
