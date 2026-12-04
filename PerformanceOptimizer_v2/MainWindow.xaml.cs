using System;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using PerformanceOptimizer.Models;
using PerformanceOptimizer.ViewModels;

namespace PerformanceOptimizer
{
    public partial class MainWindow : Window
    {
        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

        private const int DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1 = 19;
        private const int DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
        private const int DWMWA_CAPTION_COLOR = 35;
        private const int DWMWA_TEXT_COLOR = 36;

        [DllImport("shell32.dll", SetLastError = true)]
        private static extern void SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string AppID);

        public MainViewModel ViewModel { get; }

        public MainWindow()
        {
            try
            {
                SetCurrentProcessExplicitAppUserModelID("Valorant.PerformanceOptimizer");
            }
            catch { }

            InitializeComponent();
            ViewModel = new MainViewModel();
            DataContext = ViewModel;

            Loaded += async (_, _) =>
            {
                ViewModel.UpdateLayoutForWidth(ActualWidth);
                await ViewModel.ScanSystemStateAsync();
            };

            SizeChanged += (_, e) => ViewModel.UpdateLayoutForWidth(e.NewSize.Width);
        }

        protected override void OnSourceInitialized(EventArgs e)
        {
            base.OnSourceInitialized(e);
            try
            {
                var handle = new WindowInteropHelper(this).Handle;
                if (handle != IntPtr.Zero)
                {
                    int darkMode = 1;
                    if (DwmSetWindowAttribute(handle, DWMWA_USE_IMMERSIVE_DARK_MODE, ref darkMode, sizeof(int)) != 0)
                    {
                        DwmSetWindowAttribute(handle, DWMWA_USE_IMMERSIVE_DARK_MODE_BEFORE_20H1, ref darkMode, sizeof(int));
                    }

                    // Khớp nền #111317 (COLORREF 0x00BBGGRR -> 0x00171311)
                    int captionColor = 0x00171311;
                    DwmSetWindowAttribute(handle, DWMWA_CAPTION_COLOR, ref captionColor, sizeof(int));

                    int textColor = 0x00F6F4F3;
                    DwmSetWindowAttribute(handle, DWMWA_TEXT_COLOR, ref textColor, sizeof(int));
                }
            }
            catch { }
        }

        private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
        {
            if (e.Key == Key.Escape && ViewModel.IsSpecsPopupOpen)
            {
                ViewModel.CloseSpecsPopup();
                e.Handled = true;
            }
        }

        private async void BtnOpenSpecs_Click(object sender, RoutedEventArgs e)
        {
            await ViewModel.OpenSpecsPopupAsync();
        }

        private void BtnCloseSpecs_Click(object sender, RoutedEventArgs e)
        {
            ViewModel.CloseSpecsPopup();
        }

        private void SpecsBackdrop_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
        {
            ViewModel.CloseSpecsPopup();
        }

        private void SpecsModal_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
        {
            e.Handled = true;
        }

        private void BtnFilter_Click(object sender, RoutedEventArgs e)
        {
            if (sender is Button btn && btn.Tag is string category)
            {
                ViewModel.FilterByCategory(category);
            }
        }

        private void BtnClearSearch_Click(object sender, RoutedEventArgs e)
        {
            ViewModel.ClearSearch();
            TxtSearch.Focus();
        }

        private void BtnSelectValorantPreset_Click(object sender, RoutedEventArgs e)
        {
            ViewModel.SelectRecommendedValorant();
        }

        private void BtnSelectAll_Click(object sender, RoutedEventArgs e)
        {
            ViewModel.SelectAllVisible();
        }

        private void BtnDeselectAll_Click(object sender, RoutedEventArgs e)
        {
            ViewModel.DeselectAllVisible();
        }

        private async void BtnRescan_Click(object sender, RoutedEventArgs e)
        {
            await ViewModel.ScanSystemStateAsync();
        }

        private async void BtnApply_Click(object sender, RoutedEventArgs e)
        {
            await ViewModel.ApplySelectedAsync();
        }

        private async void BtnRevertSelected_Click(object sender, RoutedEventArgs e)
        {
            if (ViewModel.ReversibleSelectedCount == 0)
            {
                await ViewModel.RevertSelectedAsync();
                return;
            }

            var confirm = MessageBox.Show(
                $"Hoàn tác {ViewModel.ReversibleSelectedCount} mục đang chọn về thiết lập mặc định của Windows?",
                "Xác nhận hoàn tác",
                MessageBoxButton.YesNo,
                MessageBoxImage.Question);

            if (confirm == MessageBoxResult.Yes)
            {
                await ViewModel.RevertSelectedAsync();
            }
        }

        private async void BtnRevertSingleItem_Click(object sender, RoutedEventArgs e)
        {
            e.Handled = true;
            if (sender is FrameworkElement fe && fe.DataContext is OptimizationItem item)
            {
                await ViewModel.RevertSingleItemAsync(item);
            }
        }

        private async void BtnQuickRam_Click(object sender, RoutedEventArgs e)
        {
            await ViewModel.PurgeRamInstantlyAsync();
        }

        private async void BtnCreateRestorePoint_Click(object sender, RoutedEventArgs e)
        {
            await ViewModel.CreateRestorePointAsync();
        }

        private async void BtnCleanTempDism_Click(object sender, RoutedEventArgs e)
        {
            var confirm = MessageBox.Show(
                "Dọn sạch thư mục Temp, cache Windows Update và chạy DISM Component Cleanup?\nQuá trình có thể mất 1-2 phút.",
                "Xác nhận dọn rác hệ thống",
                MessageBoxButton.YesNo,
                MessageBoxImage.Question);

            if (confirm == MessageBoxResult.Yes)
            {
                await ViewModel.CleanTempAndDismAsync();
            }
        }

        private async void BtnToggleFpsBoost_Click(object sender, RoutedEventArgs e)
        {
            await ViewModel.ToggleFpsBoostAsync();
        }

        private void BtnToggleVanguardSafe_Click(object sender, RoutedEventArgs e)
        {
            ViewModel.ToggleVanguardSafeMode();
        }

        private void Card_MouseLeftButtonUp(object sender, MouseButtonEventArgs e)
        {
            if (!ViewModel.IsNotRunning) return;
            if (sender is FrameworkElement fe && fe.DataContext is OptimizationItem item)
            {
                item.IsSelected = !item.IsSelected;
                e.Handled = true;
            }
        }
    }
}
