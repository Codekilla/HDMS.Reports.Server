using System;
using Microsoft.Owin.Hosting;

namespace ReportServer
{
    internal static class Program
    {
        private static int Main()
        {
            try
            {
                var settings = AppSettings.Load();
                using (WebApp.Start<Startup>(settings.ListenUrl))
                {
                    Console.WriteLine("Report Server listening on " + settings.ListenUrl);
                    Console.WriteLine("Press Ctrl+C to stop.");

                    var stopping = new System.Threading.ManualResetEventSlim(false);
                    Console.CancelKeyPress += (_, eventArgs) =>
                    {
                        eventArgs.Cancel = true;
                        stopping.Set();
                    };
                    stopping.Wait();
                }
                return 0;
            }
            catch (Exception exception)
            {
                Console.Error.WriteLine(exception);
                return 1;
            }
        }
    }
}
