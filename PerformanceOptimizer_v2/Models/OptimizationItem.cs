using System.ComponentModel;
using System.Runtime.CompilerServices;

namespace PerformanceOptimizer.Models
{
    public enum OptimizationStatus
    {
        Pending,
        Running,
        Success,
        Failed,
        Reverted,
        Protected
    }

    public enum TweakId
    {
        PowerPlanTurbo,
        CpuQuantum,
        CpuPowerThrottling,
        KernelMemoryAndNtfs,
        CoreIsolationHvci,
        GraphicsHagsAndGameDvr,
        ValorantDedicatedGpu,
        MmcssGamingPriority,
        MsiModeInterrupts,
        MouseKeyboardRawInput,
        NetworkUdpGamingStack,
        EthernetOptimization,
        WifiOptimization,
        CloudflareDns,
        VanguardHypervisorProtect,
        BackgroundServicesDebloat,
        ScheduledTasksCleanup,
        TelemetryAndCopilotDebloat,
        DisableTransparencyAndMenuDelay,
        WindowsUpdateSecurityDeferral
    }

    public static class OptimizationCategories
    {
        public const string All = "Tất cả";
        public const string CpuAndPower = "CPU & Nguồn";
        public const string GpuAndInput = "Đồ họa & Chuột";
        public const string Network = "Mạng & Độ trễ";
        public const string SystemAndWindows = "Hệ thống & Windows";
    }

    public class OptimizationItem : INotifyPropertyChanged
    {
        private bool _isSelected = true;
        private OptimizationStatus _status = OptimizationStatus.Pending;
        private string _statusText = "Mặc định";
        private string _statusBrush = "#8A93A2";
        private string _statusBgBrush = "#1F242D";
        private string _statusBorderBrush = "#2E3542";
        private bool _isApplied;

        public TweakId Id { get; init; }
        public string Category { get; init; } = string.Empty;
        public string Title { get; init; } = string.Empty;
        public string Description { get; init; } = string.Empty;
        public List<string> Tags { get; init; } = new();

        public bool IsVanguardSensitive { get; init; }
        public bool RequiresRestart { get; init; }
        public bool IsFpsBoostCore { get; init; }
        public bool IsRecommendedForValorant { get; init; } = true;

        public Func<bool>? NativeApply { get; init; }
        public Func<bool>? NativeRevert { get; init; }
        public Func<bool>? CheckStatus { get; init; }

        public bool IsReversible => NativeRevert != null;
        public bool CanRevert => IsReversible && _isApplied && _status != OptimizationStatus.Running;

        public bool IsApplied
        {
            get => _isApplied;
            set
            {
                if (_isApplied != value)
                {
                    _isApplied = value;
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(CanRevert));
                    if (_status == OptimizationStatus.Pending)
                    {
                        ApplyPendingAppearance();
                    }
                }
            }
        }

        public bool IsSelected
        {
            get => _isSelected;
            set
            {
                if (_isSelected != value)
                {
                    _isSelected = value;
                    OnPropertyChanged();
                }
            }
        }

        public OptimizationStatus Status
        {
            get => _status;
            set
            {
                if (_status != value)
                {
                    _status = value;
                    UpdateStatusAppearance();
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(CanRevert));
                }
            }
        }

        public string StatusText
        {
            get => _statusText;
            set
            {
                if (_statusText != value)
                {
                    _statusText = value;
                    OnPropertyChanged();
                }
            }
        }

        public string StatusBrush
        {
            get => _statusBrush;
            set
            {
                if (_statusBrush != value)
                {
                    _statusBrush = value;
                    OnPropertyChanged();
                }
            }
        }

        public string StatusBgBrush
        {
            get => _statusBgBrush;
            set
            {
                if (_statusBgBrush != value)
                {
                    _statusBgBrush = value;
                    OnPropertyChanged();
                }
            }
        }

        public string StatusBorderBrush
        {
            get => _statusBorderBrush;
            set
            {
                if (_statusBorderBrush != value)
                {
                    _statusBorderBrush = value;
                    OnPropertyChanged();
                }
            }
        }

        public void SyncScannedState(bool applied, bool protectedByVanguard = false)
        {
            _isApplied = applied;
            OnPropertyChanged(nameof(IsApplied));

            if (protectedByVanguard && !applied)
            {
                _status = OptimizationStatus.Protected;
                StatusText = "Giữ cho Vanguard";
                StatusBrush = "#F59E0B";
                StatusBgBrush = "#281F12";
                StatusBorderBrush = "#5C4318";
            }
            else
            {
                _status = OptimizationStatus.Pending;
                ApplyPendingAppearance();
            }

            OnPropertyChanged(nameof(Status));
            OnPropertyChanged(nameof(CanRevert));
        }

        private void ApplyPendingAppearance()
        {
            if (_isApplied)
            {
                StatusText = "Đã tối ưu";
                StatusBrush = "#34C77B";
                StatusBgBrush = "#14261E";
                StatusBorderBrush = "#1F4A36";
            }
            else
            {
                StatusText = "Mặc định";
                StatusBrush = "#8A93A2";
                StatusBgBrush = "#1F242D";
                StatusBorderBrush = "#2E3542";
            }
        }

        private void UpdateStatusAppearance()
        {
            switch (_status)
            {
                case OptimizationStatus.Running:
                    StatusText = "Đang áp dụng...";
                    StatusBrush = "#60A5FA";
                    StatusBgBrush = "#152236";
                    StatusBorderBrush = "#1E3A5F";
                    break;
                case OptimizationStatus.Success:
                    StatusText = "Đã áp dụng";
                    StatusBrush = "#34C77B";
                    StatusBgBrush = "#14261E";
                    StatusBorderBrush = "#1F4A36";
                    _isApplied = true;
                    OnPropertyChanged(nameof(IsApplied));
                    break;
                case OptimizationStatus.Reverted:
                    StatusText = "Đã hoàn tác";
                    StatusBrush = "#8A93A2";
                    StatusBgBrush = "#1F242D";
                    StatusBorderBrush = "#2E3542";
                    _isApplied = false;
                    OnPropertyChanged(nameof(IsApplied));
                    break;
                case OptimizationStatus.Protected:
                    StatusText = "Giữ cho Vanguard";
                    StatusBrush = "#F59E0B";
                    StatusBgBrush = "#281F12";
                    StatusBorderBrush = "#5C4318";
                    _isApplied = false;
                    OnPropertyChanged(nameof(IsApplied));
                    break;
                case OptimizationStatus.Failed:
                    StatusText = "Không áp dụng được";
                    StatusBrush = "#F87171";
                    StatusBgBrush = "#2A1618";
                    StatusBorderBrush = "#5E2329";
                    break;
                default:
                    ApplyPendingAppearance();
                    break;
            }
        }

        public event PropertyChangedEventHandler? PropertyChanged;
        protected void OnPropertyChanged([CallerMemberName] string? name = null)
        {
            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
        }
    }
}
