using System.Diagnostics;
using System.Security.Principal;
using System.Windows;

namespace PerformanceOptimizer
{
    public partial class App : Application
    {
        protected override void OnStartup(StartupEventArgs e)
        {
            base.OnStartup(e);

            DispatcherUnhandledException += (_, args) =>
            {
                MessageBox.Show(
                    $"Đã xảy ra lỗi không mong muốn:\n{args.Exception.Message}",
                    "VALORANT Performance Optimizer",
                    MessageBoxButton.OK,
                    MessageBoxImage.Warning);
                args.Handled = true;
            };

            TaskScheduler.UnobservedTaskException += (_, args) =>
            {
                args.SetObserved();
            };

            if (!IsAdministrator())
            {
                try
                {
                    var exePath = Environment.ProcessPath;
                    if (!string.IsNullOrEmpty(exePath))
                    {
                        var startInfo = new ProcessStartInfo
                        {
                            FileName = exePath,
                            UseShellExecute = true,
                            Verb = "runas"
                        };
                        Process.Start(startInfo);
                        Shutdown();
                        return;
                    }
                }
                catch
                {
                    MessageBox.Show(
                        "Ứng dụng cần quyền Quản trị viên (Administrator) để đọc và tinh chỉnh cấu hình Windows.\n\nỨng dụng sẽ đóng lại.",
                        "Yêu cầu quyền Quản trị viên",
                        MessageBoxButton.OK,
                        MessageBoxImage.Information);
                    Shutdown();
                    return;
                }
            }
        }

        private static bool IsAdministrator()
        {
            try
            {
                var identity = WindowsIdentity.GetCurrent();
                var principal = new WindowsPrincipal(identity);
                return principal.IsInRole(WindowsBuiltInRole.Administrator);
            }
            catch
            {
                return false;
            }
        }
    }
}
