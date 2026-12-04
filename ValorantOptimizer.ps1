#Requires -Version 5.1
# VALORANT Performance Optimizer v3.0 (PowerShell + Native C# + WPF)
# Chay nhanh tu xa: irm "https://raw.githubusercontent.com/lequanghuyyyy/Performance_Optimizer_VAL/main/val.ps1" | iex

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml

if (-not ('ValOpt.AppViewModel' -as [type])) {
    $csharpSource = @'
using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net.NetworkInformation;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Data;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Microsoft.Win32;

namespace ValOpt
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

    public class HardwareSpecs
    {
        public string CpuName { get; set; }
        public string CpuDetails { get; set; }
        public string CpuArchitectureNote { get; set; }
        public bool IsLaptop { get; set; }
        public bool IsAmdProcessor { get; set; }
        public bool IsAmdDualCcdX3D { get; set; }
        public bool IsIntelHybrid { get; set; }
        public bool HasDedicatedGpu { get; set; }
        public bool IsWindows11 { get; set; }
        public double RamSizeGb { get; set; }
        public double RamAvailableGb { get; set; }
        public string GpuName { get; set; }
        public string GpuDetails { get; set; }
        public string RamTotal { get; set; }
        public string RamDetails { get; set; }
        public string DiskTotal { get; set; }
        public string DiskDetails { get; set; }
        public string OsVersion { get; set; }
        public string NetworkAdapter { get; set; }
        public string ValorantPath { get; set; }

        public string ValorantStatus
        {
            get
            {
                if (string.IsNullOrEmpty(ValorantPath))
                    return "Chưa tìm thấy VALORANT trên máy";
                return "Đã tìm thấy: " + ValorantPath;
            }
        }

        public HardwareSpecs()
        {
            CpuName = "Đang kiểm tra...";
            CpuDetails = "";
            CpuArchitectureNote = "x64";
            RamSizeGb = 16.0;
            GpuName = "Đang kiểm tra...";
            GpuDetails = "";
            RamTotal = "Đang kiểm tra...";
            RamDetails = "";
            DiskTotal = "Đang kiểm tra...";
            DiskDetails = "";
            OsVersion = "Windows";
            NetworkAdapter = "Chưa nhận diện";
            ValorantPath = "";
        }
    }

    public class MemorySnapshot
    {
        public ulong AvailableMb { get; set; }
        public ulong TotalMb { get; set; }
    }

    public class MemoryPurgeResult
    {
        public ulong AvailableBeforeMb { get; set; }
        public ulong AvailableAfterMb { get; set; }
        public ulong TotalMemoryMb { get; set; }
        public long FreedMb { get; set; }
        public bool Success { get; set; }
    }

    public class CategoryNavItem : INotifyPropertyChanged
    {
        private bool _isActive;
        private int _appliedCount;
        private int _totalCount;

        public string Key { get; set; }
        public string Label { get; set; }
        public Geometry IconGeometry { get; set; }

        public CategoryNavItem()
        {
            Key = "";
            Label = "";
            IconGeometry = Geometry.Empty;
        }

        public bool IsActive
        {
            get { return _isActive; }
            set
            {
                if (_isActive != value)
                {
                    _isActive = value;
                    OnPropertyChanged("IsActive");
                }
            }
        }

        public int AppliedCount
        {
            get { return _appliedCount; }
            set
            {
                if (_appliedCount != value)
                {
                    _appliedCount = value;
                    OnPropertyChanged("AppliedCount");
                    OnPropertyChanged("CountLabel");
                }
            }
        }

        public int TotalCount
        {
            get { return _totalCount; }
            set
            {
                if (_totalCount != value)
                {
                    _totalCount = value;
                    OnPropertyChanged("TotalCount");
                    OnPropertyChanged("CountLabel");
                }
            }
        }

        public string CountLabel
        {
            get { return _appliedCount.ToString() + "/" + _totalCount.ToString(); }
        }

        public event PropertyChangedEventHandler PropertyChanged;
        private void OnPropertyChanged(string name)
        {
            var handler = PropertyChanged;
            if (handler != null) handler(this, new PropertyChangedEventArgs(name));
        }
    }

    public class OptimizationItem : INotifyPropertyChanged
    {
        private bool _isSelected;
        private OptimizationStatus _status;
        private string _statusText;
        private string _statusBrush;
        private string _statusBgBrush;
        private string _statusBorderBrush;
        private bool _isApplied;

        public TweakId Id { get; set; }
        public string Category { get; set; }
        public string Title { get; set; }
        public string Description { get; set; }
        public List<string> Tags { get; set; }

        public bool IsVanguardSensitive { get; set; }
        public bool RequiresRestart { get; set; }
        public bool IsFpsBoostCore { get; set; }
        public bool IsRecommendedForValorant { get; set; }

        public Func<bool> NativeApply { get; set; }
        public Func<bool> NativeRevert { get; set; }
        public Func<bool> CheckStatus { get; set; }

        public OptimizationItem()
        {
            _isSelected = true;
            _status = OptimizationStatus.Pending;
            _statusText = "Mặc định";
            _statusBrush = "#8A93A2";
            _statusBgBrush = "#1F242D";
            _statusBorderBrush = "#2E3542";
            Category = "";
            Title = "";
            Description = "";
            Tags = new List<string>();
            IsRecommendedForValorant = true;
        }

        public bool IsReversible { get { return NativeRevert != null; } }
        public bool CanRevert { get { return IsReversible && _isApplied && _status != OptimizationStatus.Running; } }

        public bool IsApplied
        {
            get { return _isApplied; }
            set
            {
                if (_isApplied != value)
                {
                    _isApplied = value;
                    OnPropertyChanged("IsApplied");
                    OnPropertyChanged("CanRevert");
                    if (_status == OptimizationStatus.Pending)
                    {
                        ApplyPendingAppearance();
                    }
                }
            }
        }

        public bool IsSelected
        {
            get { return _isSelected; }
            set
            {
                if (_isSelected != value)
                {
                    _isSelected = value;
                    OnPropertyChanged("IsSelected");
                }
            }
        }

        public OptimizationStatus Status
        {
            get { return _status; }
            set
            {
                if (_status != value)
                {
                    _status = value;
                    UpdateStatusAppearance();
                    OnPropertyChanged("Status");
                    OnPropertyChanged("CanRevert");
                }
            }
        }

        public string StatusText
        {
            get { return _statusText; }
            set
            {
                if (_statusText != value)
                {
                    _statusText = value;
                    OnPropertyChanged("StatusText");
                }
            }
        }

        public string StatusBrush
        {
            get { return _statusBrush; }
            set
            {
                if (_statusBrush != value)
                {
                    _statusBrush = value;
                    OnPropertyChanged("StatusBrush");
                }
            }
        }

        public string StatusBgBrush
        {
            get { return _statusBgBrush; }
            set
            {
                if (_statusBgBrush != value)
                {
                    _statusBgBrush = value;
                    OnPropertyChanged("StatusBgBrush");
                }
            }
        }

        public string StatusBorderBrush
        {
            get { return _statusBorderBrush; }
            set
            {
                if (_statusBorderBrush != value)
                {
                    _statusBorderBrush = value;
                    OnPropertyChanged("StatusBorderBrush");
                }
            }
        }

        public void SyncScannedState(bool applied, bool protectedByVanguard)
        {
            _isApplied = applied;
            OnPropertyChanged("IsApplied");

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

            OnPropertyChanged("Status");
            OnPropertyChanged("CanRevert");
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
                    OnPropertyChanged("IsApplied");
                    break;
                case OptimizationStatus.Reverted:
                    StatusText = "Đã hoàn tác";
                    StatusBrush = "#8A93A2";
                    StatusBgBrush = "#1F242D";
                    StatusBorderBrush = "#2E3542";
                    _isApplied = false;
                    OnPropertyChanged("IsApplied");
                    break;
                case OptimizationStatus.Protected:
                    StatusText = "Giữ cho Vanguard";
                    StatusBrush = "#F59E0B";
                    StatusBgBrush = "#281F12";
                    StatusBorderBrush = "#5C4318";
                    _isApplied = false;
                    OnPropertyChanged("IsApplied");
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

        public event PropertyChangedEventHandler PropertyChanged;
        protected void OnPropertyChanged(string name)
        {
            var handler = PropertyChanged;
            if (handler != null) handler(this, new PropertyChangedEventArgs(name));
        }
    }

    public static class NativeApi
    {
        private static readonly Guid SubProcessorGuid = new Guid("54533251-82be-4824-96c1-47b60b740d00");
        private static readonly Guid ProcThrottleMaxGuid = new Guid("bc5038f7-23e0-4960-96da-33abaf5935ec");
        private static readonly Guid PerfBoostModeGuid = new Guid("be337238-0d82-4146-a960-4f3749d470c7");
        private static readonly Guid PerfEppGuid = new Guid("36687f9e-e3a5-4dbf-b1dc-15eb381c6863");

        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

        [DllImport("powrprof.dll")]
        private static extern uint PowerGetActiveScheme(IntPtr userRootPowerKey, out IntPtr activePolicyGuid);

        [DllImport("powrprof.dll")]
        private static extern uint PowerReadACValueIndex(
            IntPtr rootPowerKey,
            ref Guid schemeGuid,
            ref Guid subGroupOfPowerSettingsGuid,
            ref Guid powerSettingGuid,
            out uint acValueIndex);

        [DllImport("kernel32.dll")]
        private static extern IntPtr LocalFree(IntPtr hMem);

        [DllImport("user32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SystemParametersInfo(uint uiAction, uint uiParam, int[] pvParam, uint fWinIni);

        [DllImport("user32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);

        [DllImport("ntdll.dll")]
        private static extern int NtSetSystemInformation(int SystemInformationClass, ref int SystemInformation, int SystemInformationLength);

        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool OpenProcessToken(IntPtr ProcessHandle, uint DesiredAccess, out IntPtr TokenHandle);

        [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Auto)]
        private static extern bool LookupPrivilegeValue(string lpSystemName, string lpName, out long lpLuid);

        [StructLayout(LayoutKind.Sequential, Pack = 1)]
        private struct TOKEN_PRIVILEGES
        {
            public int PrivilegeCount;
            public long Luid;
            public int Attributes;
        }

        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool AdjustTokenPrivileges(IntPtr TokenHandle, bool DisableAllPrivileges, ref TOKEN_PRIVILEGES NewState, int BufferLength, IntPtr PreviousState, IntPtr ReturnLength);

        [StructLayout(LayoutKind.Sequential)]
        private struct MEMORYSTATUSEX
        {
            public uint dwLength;
            public uint dwMemoryLoad;
            public ulong ullTotalPhys;
            public ulong ullAvailPhys;
            public ulong ullTotalPageFile;
            public ulong ullAvailPageFile;
            public ulong ullTotalVirtual;
            public ulong ullAvailVirtual;
            public ulong ullAvailExtendedVirtual;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool CloseHandle(IntPtr hObject);

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetLogicalProcessorInformationEx(int relationshipType, IntPtr buffer, ref uint returnedLength);

        [StructLayout(LayoutKind.Sequential)]
        private struct SYSTEM_POWER_STATUS
        {
            public byte ACLineStatus;
            public byte BatteryFlag;
            public byte BatteryLifePercent;
            public byte SystemStatusFlag;
            public int BatteryLifeTime;
            public int BatteryFullLifeTime;
        }

        [DllImport("kernel32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GetSystemPowerStatus(out SYSTEM_POWER_STATUS lpSystemPowerStatus);

        private const uint SPI_SETMOUSE = 0x0004;
        private const uint SPI_SETKEYBOARDSPEED = 0x000B;
        private const uint SPI_SETKEYBOARDDELAY = 0x0017;
        private const uint SPIF_UPDATEINIFILE_AND_SENDCHANGE = 0x0003;

        public static void ApplyDarkTitleBar(Window window)
        {
            try
            {
                var handle = new WindowInteropHelper(window).Handle;
                if (handle == IntPtr.Zero) return;
                int darkMode = 1;
                if (DwmSetWindowAttribute(handle, 20, ref darkMode, sizeof(int)) != 0)
                {
                    DwmSetWindowAttribute(handle, 19, ref darkMode, sizeof(int));
                }
                int captionColor = 0x00171311;
                DwmSetWindowAttribute(handle, 35, ref captionColor, sizeof(int));
                int textColor = 0x00F6F4F3;
                DwmSetWindowAttribute(handle, 36, ref textColor, sizeof(int));
            }
            catch { }
        }

        public static bool DetectIfLaptop()
        {
            try
            {
                SYSTEM_POWER_STATUS sps;
                if (GetSystemPowerStatus(out sps) && sps.BatteryFlag != 128 && sps.BatteryFlag != 255)
                    return true;
                using (var batKey = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\CmBatt"))
                {
                    if (batKey != null) return true;
                }
            }
            catch { }
            return false;
        }

        public static bool CheckHardwareHybridCores()
        {
            try
            {
                uint len = 0;
                GetLogicalProcessorInformationEx(0, IntPtr.Zero, ref len);
                if (len == 0) return false;
                IntPtr buffer = Marshal.AllocHGlobal((int)len);
                try
                {
                    if (GetLogicalProcessorInformationEx(0, buffer, ref len))
                    {
                        int offset = 0;
                        byte firstEff = 255;
                        while (offset + 10 <= len)
                        {
                            int size = Marshal.ReadInt32(buffer, offset + 4);
                            if (size <= 0) break;
                            byte eff = Marshal.ReadByte(buffer, offset + 9);
                            if (firstEff == 255) firstEff = eff;
                            else if (eff != firstEff) return true;
                            offset += size;
                        }
                    }
                }
                finally
                {
                    Marshal.FreeHGlobal(buffer);
                }
            }
            catch { }
            return false;
        }

        public static MemorySnapshot GetMemorySnapshotMb()
        {
            var snap = new MemorySnapshot();
            try
            {
                var mem = new MEMORYSTATUSEX();
                mem.dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
                if (GlobalMemoryStatusEx(ref mem))
                {
                    snap.AvailableMb = mem.ullAvailPhys / (1024 * 1024);
                    snap.TotalMb = mem.ullTotalPhys / (1024 * 1024);
                }
            }
            catch { }
            return snap;
        }

        public static bool CleanStandbyMemory()
        {
            IntPtr token = IntPtr.Zero;
            try
            {
                using (var proc = Process.GetCurrentProcess())
                {
                    if (OpenProcessToken(proc.Handle, 0x0020 | 0x0008, out token))
                    {
                        var tp = new TOKEN_PRIVILEGES();
                        tp.PrivilegeCount = 1;
                        tp.Attributes = 0x00000002;
                        long luid;
                        if (LookupPrivilegeValue(null, "SeProfileSingleProcessPrivilege", out luid))
                        {
                            tp.Luid = luid;
                            AdjustTokenPrivileges(token, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
                        }
                    }
                }
                int command = 4; // MemoryPurgeStandbyList (an toan cho Riot Vanguard)
                int result = NtSetSystemInformation(80, ref command, sizeof(int));
                return result == 0;
            }
            catch
            {
                return false;
            }
            finally
            {
                if (token != IntPtr.Zero) CloseHandle(token);
            }
        }

        public static MemoryPurgeResult PurgeRamDetailed()
        {
            var before = GetMemorySnapshotMb();
            bool ok = CleanStandbyMemory();
            GC.Collect();
            GC.WaitForPendingFinalizers();
            Thread.Sleep(120);
            var after = GetMemorySnapshotMb();

            var res = new MemoryPurgeResult();
            res.AvailableBeforeMb = before.AvailableMb;
            res.AvailableAfterMb = after.AvailableMb;
            res.TotalMemoryMb = before.TotalMb;
            res.FreedMb = (long)after.AvailableMb - (long)before.AvailableMb;
            res.Success = ok;
            return res;
        }

        public static uint? ReadActivePowerSettingAc(Guid settingGuid)
        {
            IntPtr pScheme = IntPtr.Zero;
            try
            {
                if (PowerGetActiveScheme(IntPtr.Zero, out pScheme) != 0 || pScheme == IntPtr.Zero)
                    return null;
                Guid scheme = (Guid)Marshal.PtrToStructure(pScheme, typeof(Guid));
                Guid subGroup = SubProcessorGuid;
                Guid setting = settingGuid;
                uint value;
                if (PowerReadACValueIndex(IntPtr.Zero, ref scheme, ref subGroup, ref setting, out value) == 0)
                    return value;
            }
            catch { }
            finally
            {
                if (pScheme != IntPtr.Zero) LocalFree(pScheme);
            }
            return null;
        }

        public static bool IsPowerPlanOptimized()
        {
            uint? max = ReadActivePowerSettingAc(ProcThrottleMaxGuid);
            uint? epp = ReadActivePowerSettingAc(PerfEppGuid);
            uint? boost = ReadActivePowerSettingAc(PerfBoostModeGuid);
            if (!max.HasValue || max.Value != 100) return false;
            if (epp.HasValue && epp.Value <= 30) return true;
            return boost.HasValue && boost.Value == 2;
        }

        public static bool EnsureHighPerformancePowerPlan(HardwareSpecs hardware)
        {
            try
            {
                RunCli("powercfg.exe", "-setacvalueindex scheme_current sub_processor PROCTHROTTLEMAX 100", 15000);
                RunCli("powercfg.exe", "-setacvalueindex scheme_current sub_processor PROCTHROTTLEMIN 5", 15000);
                RunCli("powercfg.exe", "-setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 be337238-0d82-4146-a960-4f3749d470c7 2", 15000);
                int epp = (hardware != null && hardware.IsLaptop) ? 25 : ((hardware != null && hardware.IsAmdProcessor) ? 15 : 10);
                RunCli("powercfg.exe", "-setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 36687f9e-e3a5-4dbf-b1dc-15eb381c6863 " + epp.ToString(), 15000);
                RunCli("powercfg.exe", "-setactive scheme_current", 15000);
                return true;
            }
            catch { return false; }
        }

        public static bool RestoreBalancedPowerPlan()
        {
            try
            {
                RunCli("powercfg.exe", "-setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 36687f9e-e3a5-4dbf-b1dc-15eb381c6863 50", 15000);
                RunCli("powercfg.exe", "-setactive scheme_current", 15000);
                return true;
            }
            catch { return false; }
        }

        public static bool ApplyMouseKeyboardTweaks(bool raw1to1)
        {
            try
            {
                if (raw1to1)
                {
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseSpeed", "0");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseThreshold1", "0");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseThreshold2", "0");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Keyboard", "KeyboardDelay", "0");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Keyboard", "KeyboardSpeed", "31");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Accessibility\StickyKeys", "Flags", "506");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Accessibility\Keyboard Response", "Flags", "122");

                    SystemParametersInfo(SPI_SETMOUSE, 0, new int[] { 0, 0, 0 }, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                    SystemParametersInfo(SPI_SETKEYBOARDDELAY, 0, IntPtr.Zero, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                    SystemParametersInfo(SPI_SETKEYBOARDSPEED, 31, IntPtr.Zero, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                }
                else
                {
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseSpeed", "1");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseThreshold1", "6");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseThreshold2", "10");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Keyboard", "KeyboardDelay", "1");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Keyboard", "KeyboardSpeed", "31");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Accessibility\StickyKeys", "Flags", "510");
                    SetString(RegistryHive.CurrentUser, @"Control Panel\Accessibility\Keyboard Response", "Flags", "126");

                    SystemParametersInfo(SPI_SETMOUSE, 0, new int[] { 6, 10, 1 }, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                    SystemParametersInfo(SPI_SETKEYBOARDDELAY, 1, IntPtr.Zero, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                    SystemParametersInfo(SPI_SETKEYBOARDSPEED, 31, IntPtr.Zero, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                }
                return true;
            }
            catch { return false; }
        }

        public static bool ApplyMsiModeNative(bool enable)
        {
            try
            {
                using (var pciBase = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64))
                using (var pciKey = pciBase.OpenSubKey(@"SYSTEM\CurrentControlSet\Enum\PCI", true))
                {
                    if (pciKey == null) return false;
                    foreach (var devName in pciKey.GetSubKeyNames())
                    {
                        try
                        {
                            using (var devKey = pciKey.OpenSubKey(devName, true))
                            {
                                if (devKey == null) continue;
                                foreach (var instName in devKey.GetSubKeyNames())
                                {
                                    try
                                    {
                                        using (var instKey = devKey.OpenSubKey(instName, true))
                                        {
                                            if (instKey == null) continue;
                                            object clsObj = instKey.GetValue("Class");
                                            string devClass = clsObj != null ? clsObj.ToString() : "";
                                            bool isDisplay = devClass.Equals("Display", StringComparison.OrdinalIgnoreCase);
                                            bool isNet = devClass.Equals("Net", StringComparison.OrdinalIgnoreCase);
                                            if (!isDisplay && !isNet) continue;

                                            using (var devParams = instKey.CreateSubKey("Device Parameters", true))
                                            {
                                                if (devParams == null) continue;
                                                using (var intMgmt = devParams.CreateSubKey("Interrupt Management", true))
                                                {
                                                    if (intMgmt == null) continue;
                                                    if (enable)
                                                    {
                                                        using (var msiKey = intMgmt.CreateSubKey("MessageSignaledInterruptProperties", true))
                                                        {
                                                            if (msiKey != null) msiKey.SetValue("MSISupported", 1, RegistryValueKind.DWord);
                                                        }
                                                        using (var affKey = intMgmt.OpenSubKey("Affinity Policy", true))
                                                        {
                                                            if (affKey != null) affKey.DeleteValue("DevicePriority", false);
                                                        }
                                                    }
                                                    else
                                                    {
                                                        using (var affKey = intMgmt.OpenSubKey("Affinity Policy", true))
                                                        {
                                                            if (affKey != null) affKey.DeleteValue("DevicePriority", false);
                                                        }
                                                        if (isNet)
                                                        {
                                                            using (var msiKey = intMgmt.OpenSubKey("MessageSignaledInterruptProperties", true))
                                                            {
                                                                if (msiKey != null) msiKey.DeleteValue("MSISupported", false);
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    catch { }
                                }
                            }
                        }
                        catch { }
                    }
                }
                return true;
            }
            catch { return false; }
        }

        public static bool IsCloudflareDnsActive()
        {
            try
            {
                foreach (var ni in NetworkInterface.GetAllNetworkInterfaces())
                {
                    if (ni.OperationalStatus != OperationalStatus.Up) continue;
                    if (ni.NetworkInterfaceType != NetworkInterfaceType.Ethernet &&
                        ni.NetworkInterfaceType != NetworkInterfaceType.Wireless80211) continue;
                    var props = ni.GetIPProperties();
                    foreach (var ip in props.DnsAddresses)
                    {
                        if (ip.ToString() == "1.1.1.1") return true;
                    }
                }
            }
            catch { }
            return false;
        }

        public static bool SetCloudflareDns(bool enableDoH)
        {
            try
            {
                string psDns = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' } | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ServerAddresses @('1.1.1.1', '1.0.0.1') -ErrorAction SilentlyContinue }";
                RunCli("powershell.exe", "-NoProfile -NonInteractive -Command \"" + psDns + "\"", 12000);
                if (enableDoH && GetOsBuildNumber() >= 22000)
                {
                    RunCli("netsh.exe", "dns add encryption server=1.1.1.1 dohtemplate=https://cloudflare-dns.com/dns-query autoupgrade=yes udpfallback=yes", 5000);
                    RunCli("netsh.exe", "dns add encryption server=1.0.0.1 dohtemplate=https://cloudflare-dns.com/dns-query autoupgrade=yes udpfallback=yes", 5000);
                }
                return true;
            }
            catch { return false; }
        }

        public static bool ResetDnsToDefault()
        {
            try
            {
                string psReset = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ResetServerAddresses -ErrorAction SilentlyContinue }";
                RunCli("powershell.exe", "-NoProfile -NonInteractive -Command \"" + psReset + "\"", 12000);
                return true;
            }
            catch { return false; }
        }

        public static int GetOsBuildNumber()
        {
            try
            {
                string b = GetString(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion", "CurrentBuildNumber", "0");
                int build;
                if (int.TryParse(b, out build) && build > 0) return build;
            }
            catch { }
            return Environment.OSVersion.Version.Build;
        }

        public static bool SetDword(RegistryHive hive, string subKey, string valueName, int value)
        {
            try
            {
                using (var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (var key = baseKey.CreateSubKey(subKey, true))
                {
                    if (key != null) key.SetValue(valueName, value, RegistryValueKind.DWord);
                    return true;
                }
            }
            catch { return false; }
        }

        public static bool SetString(RegistryHive hive, string subKey, string valueName, string value)
        {
            try
            {
                using (var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (var key = baseKey.CreateSubKey(subKey, true))
                {
                    if (key != null) key.SetValue(valueName, value, RegistryValueKind.String);
                    return true;
                }
            }
            catch { return false; }
        }

        public static bool DeleteValue(RegistryHive hive, string subKey, string valueName)
        {
            try
            {
                using (var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (var key = baseKey.OpenSubKey(subKey, true))
                {
                    if (key != null && key.GetValue(valueName) != null)
                        key.DeleteValue(valueName, false);
                    return true;
                }
            }
            catch { return false; }
        }

        public static int GetDword(RegistryHive hive, string subKey, string valueName, int defaultValue)
        {
            try
            {
                using (var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (var key = baseKey.OpenSubKey(subKey, false))
                {
                    if (key == null) return defaultValue;
                    object val = key.GetValue(valueName);
                    if (val == null) return defaultValue;
                    if (val is int) return (int)val;
                    if (val is long) return (int)(long)val;
                    int parsed;
                    if (int.TryParse(val.ToString(), out parsed)) return parsed;
                    return defaultValue;
                }
            }
            catch { return defaultValue; }
        }

        public static string GetString(RegistryHive hive, string subKey, string valueName, string defaultValue)
        {
            try
            {
                using (var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (var key = baseKey.OpenSubKey(subKey, false))
                {
                    if (key == null) return defaultValue;
                    object val = key.GetValue(valueName);
                    return val != null ? val.ToString() : defaultValue;
                }
            }
            catch { return defaultValue; }
        }

        public static bool KeyExists(RegistryHive hive, string subKey)
        {
            try
            {
                using (var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (var key = baseKey.OpenSubKey(subKey, false))
                {
                    return key != null;
                }
            }
            catch { return false; }
        }

        public static bool ValueExists(RegistryHive hive, string subKey, string valueName)
        {
            try
            {
                using (var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Registry64))
                using (var key = baseKey.OpenSubKey(subKey, false))
                {
                    return key != null && key.GetValue(valueName) != null;
                }
            }
            catch { return false; }
        }

        public static bool RunCli(string fileName, string arguments, int timeoutMs)
        {
            try
            {
                var psi = new ProcessStartInfo();
                psi.FileName = fileName;
                psi.Arguments = arguments;
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = false;
                psi.RedirectStandardError = false;

                using (var proc = Process.Start(psi))
                {
                    if (proc == null) return false;
                    if (!proc.WaitForExit(timeoutMs))
                    {
                        try { proc.Kill(); } catch { }
                        return false;
                    }
                    return proc.ExitCode == 0;
                }
            }
            catch { return false; }
        }

        public static bool RunEncodedPowerShell(string script, int timeoutMs)
        {
            try
            {
                byte[] bytes = Encoding.Unicode.GetBytes(script);
                string b64 = Convert.ToBase64String(bytes);
                return RunCli("powershell.exe", "-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand " + b64, timeoutMs);
            }
            catch { return false; }
        }

        public static void SetServiceStartup(string serviceName, string startupType)
        {
            if (serviceName.Equals("vgc", StringComparison.OrdinalIgnoreCase) ||
                serviceName.Equals("vgk", StringComparison.OrdinalIgnoreCase))
                return;

            if (serviceName.StartsWith("BcastDVRUserService", StringComparison.OrdinalIgnoreCase))
            {
                int startVal = startupType.Equals("disabled", StringComparison.OrdinalIgnoreCase) ? 4 : 3;
                SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\BcastDVRUserService", "Start", startVal);
                return;
            }
            RunCli("sc.exe", "config " + serviceName + " start= " + startupType, 15000);
        }

        public static void StopService(string serviceName)
        {
            if (serviceName.Equals("vgc", StringComparison.OrdinalIgnoreCase) ||
                serviceName.Equals("vgk", StringComparison.OrdinalIgnoreCase))
                return;
            RunCli("sc.exe", "stop " + serviceName, 15000);
        }

        public static void StartService(string serviceName)
        {
            RunCli("sc.exe", "start " + serviceName, 15000);
        }

        public static void SetScheduledTaskState(string taskPath, bool enable)
        {
            string flag = enable ? "/Enable" : "/Disable";
            RunCli("schtasks.exe", "/Change /TN \"" + taskPath + "\" " + flag, 15000);
        }
    }

    public static class HardwareDetector
    {
        private static bool ContainsCI(string source, string term)
        {
            if (string.IsNullOrEmpty(source) || string.IsNullOrEmpty(term)) return false;
            return source.IndexOf(term, StringComparison.OrdinalIgnoreCase) >= 0;
        }

        private static int ScoreGpu(string name, string vendorId)
        {
            if (string.IsNullOrWhiteSpace(name)) return -1;
            string upper = name.ToUpperInvariant();

            if (upper.Contains("MICROSOFT BASIC") || upper.Contains("VIRTUAL") ||
                upper.Contains("PARSEC") || upper.Contains("CITRIX") || upper.Contains("REMOTE"))
                return 0;

            bool isIntegrated = upper.Contains("INTEL(R) UHD") ||
                                upper.Contains("INTEL(R) HD") ||
                                upper.Contains("INTEL(R) IRIS") ||
                                upper.Contains("INTEL GRAPHICS") ||
                                upper.Contains("RADEON(TM) GRAPHICS") ||
                                upper.Contains("RADEON GRAPHICS") ||
                                upper.Contains("VEGA 3") || upper.Contains("VEGA 6") ||
                                upper.Contains("VEGA 7") || upper.Contains("VEGA 8") ||
                                upper.Contains("VEGA 11");
            if (isIntegrated) return 20;

            if (upper.Contains("RTX") || upper.Contains("GTX") || upper.Contains("GEFORCE") || upper.Contains("NVIDIA") || ContainsCI(vendorId, "10DE"))
            {
                int score = 100;
                if (upper.Contains("RTX")) score += 20;
                else if (upper.Contains("GTX")) score += 10;
                return score;
            }

            if (upper.Contains("RADEON RX") || upper.Contains("RADEON PRO") || upper.Contains("RX ") || ContainsCI(vendorId, "1002"))
                return 90;

            if (upper.Contains("ARC") || upper.Contains("INTEL ARC"))
                return 85;

            return 30;
        }

        private static string ExtractGpuName(RegistryKey devKey, out string matchingDeviceId)
        {
            object midObj = devKey.GetValue("MatchingDeviceId");
            matchingDeviceId = midObj != null ? midObj.ToString().Trim() : "";

            object descObj = devKey.GetValue("DriverDesc");
            string name = descObj != null ? descObj.ToString().Trim() : "";
            if (!string.IsNullOrEmpty(name) && !name.StartsWith("@")) return name;

            object adapterVal = devKey.GetValue("HardwareInformation.AdapterString");
            if (adapterVal is string)
            {
                string s = ((string)adapterVal).Trim();
                if (!string.IsNullOrEmpty(s)) return s;
            }
            else if (adapterVal is byte[])
            {
                byte[] bytes = (byte[])adapterVal;
                if (bytes.Length > 0)
                {
                    try
                    {
                        string sBin = Encoding.Unicode.GetString(bytes).Trim('\0', ' ', '\r', '\n');
                        if (!string.IsNullOrEmpty(sBin)) return sBin;
                    }
                    catch { }
                }
            }

            object devObj = devKey.GetValue("DeviceDesc");
            string devDesc = devObj != null ? devObj.ToString().Trim() : "";
            if (!string.IsNullOrEmpty(devDesc))
            {
                int idx = devDesc.LastIndexOf(';');
                if (idx >= 0 && idx < devDesc.Length - 1) devDesc = devDesc.Substring(idx + 1).Trim();
                if (!string.IsNullOrEmpty(devDesc)) return devDesc;
            }

            return "";
        }

        public static List<string> FindValorantExecutablePaths()
        {
            var found = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            Action<string> tryAdd = delegate(string path)
            {
                if (!string.IsNullOrWhiteSpace(path))
                {
                    try
                    {
                        if (File.Exists(path)) found.Add(Path.GetFullPath(path));
                    }
                    catch { }
                }
            };

            // 1. RiotClientInstalls.json
            try
            {
                string installsJson = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData),
                    @"Riot Games\RiotClientInstalls.json");
                if (File.Exists(installsJson))
                {
                    string json = File.ReadAllText(installsJson);
                    foreach (Match m in Regex.Matches(json, "\"([^\"]+)\""))
                    {
                        string raw = m.Groups[1].Value.Replace("\\\\", "\\").Replace("\\/", "\\").Replace('/', '\\');
                        if (ContainsCI(raw, "RiotClientServices.exe"))
                        {
                            tryAdd(raw);
                        }
                        else if (ContainsCI(raw, "VALORANT"))
                        {
                            if (raw.EndsWith(".exe", StringComparison.OrdinalIgnoreCase))
                            {
                                tryAdd(raw);
                            }
                            else
                            {
                                tryAdd(Path.Combine(raw, @"ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe"));
                                tryAdd(Path.Combine(raw, "VALORANT.exe"));
                            }
                        }
                    }
                }
            }
            catch { }

            // 2. Registry Uninstall
            try
            {
                RegistryHive[] hives = new RegistryHive[] { RegistryHive.CurrentUser, RegistryHive.LocalMachine };
                foreach (var hive in hives)
                {
                    string loc = NativeApi.GetString(hive, @"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Riot Game valorant.live", "InstallLocation", "");
                    if (!string.IsNullOrWhiteSpace(loc))
                    {
                        tryAdd(Path.Combine(loc, @"ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe"));
                        tryAdd(Path.Combine(loc, "VALORANT.exe"));
                    }
                }
            }
            catch { }

            // 3. Quet cac o dia co dinh
            try
            {
                foreach (var drive in DriveInfo.GetDrives())
                {
                    if (drive.DriveType != DriveType.Fixed || !drive.IsReady) continue;
                    string root = drive.Name;
                    tryAdd(Path.Combine(root, @"Riot Games\VALORANT\live\ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe"));
                    tryAdd(Path.Combine(root, @"Riot Games\VALORANT\live\VALORANT.exe"));
                    tryAdd(Path.Combine(root, @"Riot Games\Riot Client\RiotClientServices.exe"));
                }
            }
            catch { }

            return found.ToList();
        }

        private static string DetectActiveNetworkAdapter()
        {
            try
            {
                var candidates = NetworkInterface.GetAllNetworkInterfaces()
                    .Where(ni => ni.OperationalStatus == OperationalStatus.Up &&
                                 (ni.NetworkInterfaceType == NetworkInterfaceType.Ethernet ||
                                  ni.NetworkInterfaceType == NetworkInterfaceType.Wireless80211))
                    .OrderByDescending(ni => ni.NetworkInterfaceType == NetworkInterfaceType.Ethernet)
                    .ToList();
                if (candidates.Count > 0)
                {
                    var active = candidates[0];
                    string typeLabel = active.NetworkInterfaceType == NetworkInterfaceType.Ethernet ? "Ethernet" : "Wi-Fi";
                    return active.Description + " (" + typeLabel + ")";
                }
            }
            catch { }
            return "Không có kết nối mạng vật lý đang hoạt động";
        }

        public static HardwareSpecs Detect()
        {
            var specs = new HardwareSpecs();
            int build = NativeApi.GetOsBuildNumber();
            specs.IsLaptop = NativeApi.DetectIfLaptop();
            specs.IsWindows11 = build >= 22000;

            // CPU
            try
            {
                string cpuName = NativeApi.GetString(RegistryHive.LocalMachine, @"HARDWARE\DESCRIPTION\System\CentralProcessor\0", "ProcessorNameString", "Bộ xử lý x64").Trim();
                specs.CpuName = cpuName;
                int threads = Environment.ProcessorCount;

                specs.IsAmdProcessor = ContainsCI(cpuName, "AMD") || ContainsCI(cpuName, "Ryzen") ||
                                       ContainsCI(cpuName, "Threadripper") || ContainsCI(cpuName, "Athlon");

                if (specs.IsAmdProcessor)
                {
                    if (ContainsCI(cpuName, "7900X3D") || ContainsCI(cpuName, "7950X3D") ||
                        ContainsCI(cpuName, "9900X3D") || ContainsCI(cpuName, "9950X3D"))
                    {
                        specs.IsAmdDualCcdX3D = true;
                        specs.CpuArchitectureNote = "AMD Dual-CCD 3D V-Cache";
                        specs.CpuDetails = threads + " luồng • Giữ Core Parking để ưu tiên CCD có V-Cache";
                    }
                    else if (ContainsCI(cpuName, "X3D"))
                    {
                        specs.CpuArchitectureNote = "AMD Single-CCD 3D V-Cache";
                        specs.CpuDetails = threads + " luồng • Tối ưu xung nhịp & L3 Cache cho Valorant";
                    }
                    else
                    {
                        specs.CpuArchitectureNote = specs.IsLaptop ? "AMD Ryzen Mobile" : "AMD Ryzen Desktop";
                        specs.CpuDetails = threads + " luồng • Tối ưu CPPC Boost theo cấu hình " + (specs.IsLaptop ? "Laptop" : "PC");
                    }
                }
                else if (ContainsCI(cpuName, "Intel") || ContainsCI(cpuName, "Core"))
                {
                    bool isHybrid = NativeApi.CheckHardwareHybridCores();
                    if (!isHybrid)
                    {
                        bool isNonHybridSku = Regex.IsMatch(cpuName, @"(i5-12[45]00|i3-1[234]\d{2})", RegexOptions.IgnoreCase);
                        if (!isNonHybridSku)
                        {
                            isHybrid = Regex.IsMatch(cpuName, @"(i[79]-1[234]\d{2}|i5-1[34]\d{2}|i5-12600K|Ultra\s*[579]|2[468]5K)", RegexOptions.IgnoreCase);
                        }
                    }
                    specs.IsIntelHybrid = isHybrid;
                    specs.CpuArchitectureNote = isHybrid ? "Intel Hybrid (P-Core + E-Core)" : "Intel x64";
                    specs.CpuDetails = isHybrid
                        ? threads + " luồng • Giữ Intel Thread Director phân luồng P-Core"
                        : threads + " luồng • " + (specs.IsLaptop ? "Laptop" : "Desktop") + " x64";
                }
                else
                {
                    specs.CpuDetails = threads + " luồng xử lý";
                }
            }
            catch
            {
                specs.CpuName = "Bộ xử lý x64";
                specs.CpuDetails = Environment.ProcessorCount + " luồng xử lý";
            }

            // RAM
            var mem = NativeApi.GetMemorySnapshotMb();
            if (mem.TotalMb > 0)
            {
                double totalGb = Math.Round(mem.TotalMb / 1024.0, 1);
                double availGb = Math.Round(mem.AvailableMb / 1024.0, 1);
                specs.RamSizeGb = totalGb;
                specs.RamAvailableGb = availGb;
                specs.RamTotal = string.Format("{0:0.#} GB RAM", totalGb);
                specs.RamDetails = string.Format("Đang trống {0:0.#} GB / {1:0.#} GB", availGb, totalGb);
            }

            // GPU
            try
            {
                string bestGpu = "";
                int bestScore = -1;

                using (var root = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64))
                {
                    using (var classKey = root.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}"))
                    {
                        if (classKey != null)
                        {
                            foreach (var sub in classKey.GetSubKeyNames())
                            {
                                int dummy;
                                if (!int.TryParse(sub, out dummy)) continue;
                                using (var devKey = classKey.OpenSubKey(sub))
                                {
                                    if (devKey == null) continue;
                                    string matchId;
                                    string name = ExtractGpuName(devKey, out matchId);
                                    int score = ScoreGpu(name, matchId);
                                    if (score > bestScore) { bestScore = score; bestGpu = name; }
                                }
                            }
                        }
                    }

                    using (var videoKey = root.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Video"))
                    {
                        if (videoKey != null)
                        {
                            foreach (var guidName in videoKey.GetSubKeyNames())
                            {
                                using (var guidKey = videoKey.OpenSubKey(guidName))
                                {
                                    if (guidKey == null) continue;
                                    foreach (var sub in guidKey.GetSubKeyNames())
                                    {
                                        int dummy;
                                        if (!int.TryParse(sub, out dummy)) continue;
                                        using (var devKey = guidKey.OpenSubKey(sub))
                                        {
                                            if (devKey == null) continue;
                                            string matchId;
                                            string name = ExtractGpuName(devKey, out matchId);
                                            int score = ScoreGpu(name, matchId);
                                            if (score > bestScore) { bestScore = score; bestGpu = name; }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                specs.HasDedicatedGpu = bestScore >= 50;
                specs.GpuName = string.IsNullOrEmpty(bestGpu) ? "Card đồ họa hệ thống" : bestGpu;
                specs.GpuDetails = specs.HasDedicatedGpu
                    ? "GPU rời (Hỗ trợ HAGS, MSI Mode & ép High Performance)"
                    : "GPU tích hợp (Giữ HAGS mặc định để tránh nghẽn RAM)";
            }
            catch
            {
                specs.GpuName = "Card đồ họa hệ thống";
            }

            // Disk
            try
            {
                string sysDrive = Path.GetPathRoot(Environment.SystemDirectory) ?? @"C:\";
                var di = new DriveInfo(sysDrive);
                double totalDisk = Math.Round(di.TotalSize / (1024.0 * 1024.0 * 1024.0), 0);
                double freeDisk = Math.Round(di.AvailableFreeSpace / (1024.0 * 1024.0 * 1024.0), 0);
                specs.DiskTotal = "Ổ " + di.Name.TrimEnd('\\') + " (" + di.DriveFormat + ")";
                specs.DiskDetails = string.Format("Còn trống {0:0} GB / {1:0} GB", freeDisk, totalDisk);
            }
            catch
            {
                specs.DiskTotal = "Ổ C:";
            }

            // OS & Network & Valorant
            string edition = NativeApi.GetString(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion", "ProductName", "");
            string displayVer = NativeApi.GetString(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion", "DisplayVersion", "");
            if (build >= 22000 && ContainsCI(edition, "Windows 10"))
            {
                edition = Regex.Replace(edition, "Windows 10", "Windows 11", RegexOptions.IgnoreCase);
            }
            if (!string.IsNullOrEmpty(displayVer)) edition = edition + " " + displayVer;
            specs.OsVersion = string.IsNullOrEmpty(edition)
                ? string.Format("Windows {0} (Build {1})", specs.IsWindows11 ? "11" : "10", build)
                : string.Format("{0} (Build {1})", edition, build);

            specs.NetworkAdapter = DetectActiveNetworkAdapter();

            var valPaths = FindValorantExecutablePaths();
            string shipping = valPaths.FirstOrDefault(p => ContainsCI(p, "VALORANT-Win64-Shipping.exe"));
            specs.ValorantPath = !string.IsNullOrEmpty(shipping) ? shipping : (valPaths.Count > 0 ? valPaths[0] : "");

            return specs;
        }
    }

    public static class TweakCatalog
    {
        public static List<OptimizationItem> BuildItems(HardwareSpecs hardware)
        {
            var list = new List<OptimizationItem>();

            // 1. CPU & Nguon
            list.Add(new OptimizationItem
            {
                Id = TweakId.PowerPlanTurbo,
                Category = OptimizationCategories.CpuAndPower,
                Title = "Gói nguồn & Max Turbo Boost",
                Description = hardware.IsLaptop
                    ? "Mở khóa xung tối đa 100% và đặt EPP = 25% ngay trên gói nguồn hiện tại, giữ an toàn điện áp/nhiệt cho Laptop."
                    : "Mở khóa xung Turbo 100% (Min 5% để nhân rảnh nghỉ C-State), đặt EPP tối ưu cho CPU Desktop.",
                Tags = new List<string> { "Tự thích ứng PC/Laptop", "Ổn định FPS" },
                IsFpsBoostCore = true,
                CheckStatus = delegate { return NativeApi.IsPowerPlanOptimized(); },
                NativeApply = delegate { return NativeApi.EnsureHighPerformancePowerPlan(hardware); },
                NativeRevert = delegate { return NativeApi.RestoreBalancedPowerPlan(); }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.CpuQuantum,
                Category = OptimizationCategories.CpuAndPower,
                Title = "Ưu tiên cửa sổ game (Win32PrioritySeparation = 38)",
                Description = "Cấu hình bộ lập lịch CPU ưu tiên luồng của cửa sổ đang chơi (Foreground), giảm độ trễ khung hình khi combat.",
                Tags = new List<string> { "Giảm Input Lag", "CPU Scheduler" },
                IsFpsBoostCore = true,
                CheckStatus = delegate { return NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 2) == 38; },
                NativeApply = delegate { return NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 38); },
                NativeRevert = delegate { return NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 2); }
            });

            string cpuHint = hardware.IsAmdDualCcdX3D
                ? "Phát hiện AMD Dual-CCD X3D: giữ nguyên Core Parking để dồn luồng vào CCD 3D V-Cache."
                : (hardware.IsIntelHybrid
                    ? "Phát hiện Intel Hybrid: giữ Power Throttling mặc định để Intel Thread Director phân đúng P-Core."
                    : "Tắt Power Throttling cho ứng dụng chạy nền/game để giữ xung CPU ổn định trong trận.");

            list.Add(new OptimizationItem
            {
                Id = TweakId.CpuPowerThrottling,
                Category = OptimizationCategories.CpuAndPower,
                Title = "Điều phối nhân CPU & Power Throttling",
                Description = cpuHint,
                Tags = new List<string> { hardware.IsAmdDualCcdX3D ? "AMD X3D Aware" : (hardware.IsIntelHybrid ? "Intel Hybrid Aware" : "Giữ xung ổn định") },
                IsFpsBoostCore = true,
                CheckStatus = delegate
                {
                    int expected = hardware.IsIntelHybrid ? 0 : 1;
                    return NativeApi.ValueExists(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff")
                        && NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff", -1) == expected;
                },
                NativeApply = delegate
                {
                    int ptOff = hardware.IsIntelHybrid ? 0 : 1;
                    return NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff", ptOff);
                },
                NativeRevert = delegate { return NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff"); }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.KernelMemoryAndNtfs,
                Category = OptimizationCategories.CpuAndPower,
                Title = "Bộ nhớ Kernel trên RAM & tối ưu NTFS",
                Description = hardware.RamSizeGb >= 7.5
                    ? "Giữ nhân Windows trên RAM (DisablePagingExecutive = 1), đặt LargeSystemCache = 0 để nhường RAM cho Valorant và tắt ghi LastAccess NTFS."
                    : "Tắt LargeSystemCache và NTFS LastAccess (máy < 8GB giữ DisablePagingExecutive = 0 để tránh thiếu RAM).",
                Tags = new List<string> { "Giảm khựng ổ cứng", "Cần khởi động lại" },
                RequiresRestart = true,
                CheckStatus = delegate
                {
                    int ntfs = NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\FileSystem", "NtfsDisableLastAccessUpdate", 0);
                    int paging = NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "DisablePagingExecutive", 0);
                    return ntfs == 1 && (hardware.RamSizeGb < 7.5 || paging == 1);
                },
                NativeApply = delegate
                {
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "LargeSystemCache", 0);
                    int disablePaging = hardware.RamSizeGb >= 7.5 ? 1 : 0;
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "DisablePagingExecutive", disablePaging);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\FileSystem", "NtfsDisableLastAccessUpdate", 1);
                    return true;
                },
                NativeRevert = delegate
                {
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "LargeSystemCache", 0);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "DisablePagingExecutive", 0);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\FileSystem", "NtfsDisableLastAccessUpdate", 0);
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.CoreIsolationHvci,
                Category = OptimizationCategories.CpuAndPower,
                Title = "Tắt Core Isolation / Memory Integrity (HVCI)",
                Description = hardware.IsWindows11
                    ? "Giảm tải bảo mật CPU để tăng 5-15% FPS. LƯU Ý WIN 11: Riot Vanguard thường yêu cầu HVCI/VBS bật (tránh lỗi VAN9005/VAN1067). Chỉ tắt khi bạn đã kiểm tra máy vẫn vào được Valorant."
                    : "Tắt Memory Integrity (HVCI) giúp tăng 5-15% FPS trên CPU. An toàn hơn trên Windows 10, cần khởi động lại máy.",
                Tags = new List<string> { hardware.IsWindows11 ? "Cảnh báo Vanguard Win 11" : "Tùy chọn nâng cao", "Cần khởi động lại" },
                IsVanguardSensitive = true,
                RequiresRestart = true,
                IsRecommendedForValorant = !hardware.IsWindows11,
                IsSelected = false,
                CheckStatus = delegate { return NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 1) == 0; },
                NativeApply = delegate { return NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 0); },
                NativeRevert = delegate { return NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 1); }
            });

            // 2. Do hoa & Chuot
            list.Add(new OptimizationItem
            {
                Id = TweakId.GraphicsHagsAndGameDvr,
                Category = OptimizationCategories.GpuAndInput,
                Title = "Bật Game Mode, HAGS & tắt GameDVR / Xbox Capture",
                Description = hardware.HasDedicatedGpu
                    ? "Bật Windows Game Mode, bật Hardware-Accelerated GPU Scheduling (HAGS) cho GPU rời và tắt quay nền GameDVR gây tụt FPS."
                    : "Bật Windows Game Mode và tắt quay nền GameDVR. Giữ HAGS mặc định cho GPU tích hợp để tránh nghẽn RAM.",
                Tags = new List<string> { "Game Mode", "Tắt GameDVR", "Cần khởi động lại" },
                IsFpsBoostCore = true,
                RequiresRestart = true,
                CheckStatus = delegate
                {
                    bool dvrOff = NativeApi.GetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_Enabled", 1) == 0
                               && NativeApi.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\GameDVR", "AllowGameDVR", 1) == 0;
                    bool gameModeOn = NativeApi.GetDword(RegistryHive.CurrentUser, @"Software\Microsoft\GameBar", "AllowAutoGameMode", 0) == 1;
                    bool hagsOk = !hardware.HasDedicatedGpu || NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\GraphicsDrivers", "HwSchMode", 1) == 2;
                    return dvrOff && gameModeOn && hagsOk;
                },
                NativeApply = delegate
                {
                    int hwSch = hardware.HasDedicatedGpu ? 2 : 1;
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\GraphicsDrivers", "HwSchMode", hwSch);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\GameBar", "AllowAutoGameMode", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\GameBar", "AutoGameModeEnabled", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_Enabled", 0);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_FSEBehaviorMode", 0);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\GameDVR", "AppCaptureEnabled", 0);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\GameDVR", "AllowGameDVR", 0);
                    return true;
                },
                NativeRevert = delegate
                {
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\GraphicsDrivers", "HwSchMode", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_Enabled", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_FSEBehaviorMode", 0);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\GameDVR", "AppCaptureEnabled", 1);
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\GameDVR", "AllowGameDVR");
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.ValorantDedicatedGpu,
                Category = OptimizationCategories.GpuAndInput,
                Title = "Ép GPU rời hiệu năng cao cho VALORANT & Riot Client",
                Description = hardware.HasDedicatedGpu
                    ? "Tự động tìm đường dẫn cài VALORANT từ RiotClientInstalls.json và gán GpuPreference=2 (High Performance) trong Windows DirectX."
                    : "Máy hiện chỉ dùng GPU tích hợp (iGPU) nên không cần ép chuyển card đồ họa rời.",
                Tags = new List<string> { "VALORANT-Win64-Shipping", "DirectX GPU" },
                IsFpsBoostCore = true,
                IsRecommendedForValorant = hardware.HasDedicatedGpu,
                IsSelected = hardware.HasDedicatedGpu,
                CheckStatus = delegate
                {
                    if (!hardware.HasDedicatedGpu) return false;
                    var paths = HardwareDetector.FindValorantExecutablePaths();
                    if (paths.Count == 0) return false;
                    return paths.All(p => NativeApi.GetString(RegistryHive.CurrentUser, @"Software\Microsoft\DirectX\UserGpuPreferences", p, "").IndexOf("GpuPreference=2", StringComparison.OrdinalIgnoreCase) >= 0);
                },
                NativeApply = delegate
                {
                    if (!hardware.HasDedicatedGpu) return true;
                    var paths = HardwareDetector.FindValorantExecutablePaths();
                    if (paths.Count == 0) return false;
                    foreach (var p in paths)
                        NativeApi.SetString(RegistryHive.CurrentUser, @"Software\Microsoft\DirectX\UserGpuPreferences", p, "GpuPreference=2;");
                    return true;
                },
                NativeRevert = delegate
                {
                    var paths = HardwareDetector.FindValorantExecutablePaths();
                    foreach (var p in paths)
                        NativeApi.DeleteValue(RegistryHive.CurrentUser, @"Software\Microsoft\DirectX\UserGpuPreferences", p);
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.MmcssGamingPriority,
                Category = OptimizationCategories.GpuAndInput,
                Title = "Ưu tiên luồng & GPU qua Windows MMCSS (Games)",
                Description = "Đặt GPU Priority = 8, Priority = 6 và Scheduling Category = High trong hồ sơ Multimedia Games của Windows để ổn định 1% Low FPS.",
                Tags = new List<string> { "MMCSS Games", "1% Low FPS" },
                IsFpsBoostCore = true,
                CheckStatus = delegate
                {
                    const string k = @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games";
                    return NativeApi.GetDword(RegistryHive.LocalMachine, k, "GPU Priority", 0) == 8
                        && NativeApi.GetDword(RegistryHive.LocalMachine, k, "Priority", 0) == 6;
                },
                NativeApply = delegate
                {
                    const string k = @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games";
                    NativeApi.SetDword(RegistryHive.LocalMachine, k, "GPU Priority", 8);
                    NativeApi.SetDword(RegistryHive.LocalMachine, k, "Priority", 6);
                    NativeApi.SetString(RegistryHive.LocalMachine, k, "Scheduling Category", "High");
                    NativeApi.SetString(RegistryHive.LocalMachine, k, "SFIO Priority", "High");
                    return true;
                },
                NativeRevert = delegate
                {
                    const string k = @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games";
                    NativeApi.SetDword(RegistryHive.LocalMachine, k, "GPU Priority", 8);
                    NativeApi.SetDword(RegistryHive.LocalMachine, k, "Priority", 2);
                    NativeApi.SetString(RegistryHive.LocalMachine, k, "Scheduling Category", "Medium");
                    NativeApi.SetString(RegistryHive.LocalMachine, k, "SFIO Priority", "Normal");
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.MsiModeInterrupts,
                Category = OptimizationCategories.GpuAndInput,
                Title = "Ngắt MSI Mode cho GPU & Card mạng",
                Description = "Bật Message Signaled Interrupts (MSI) để giảm độ trễ ngắt DPC Latency. Không ép DevicePriority=High để tránh ảnh hưởng chuột polling 1000Hz+.",
                Tags = new List<string> { "DPC Latency", "Cần khởi động lại" },
                RequiresRestart = true,
                CheckStatus = delegate
                {
                    try
                    {
                        using (var pciBase = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64))
                        using (var pciKey = pciBase.OpenSubKey(@"SYSTEM\CurrentControlSet\Enum\PCI"))
                        {
                            if (pciKey == null) return false;
                            foreach (var dev in pciKey.GetSubKeyNames())
                            {
                                using (var devKey = pciKey.OpenSubKey(dev))
                                {
                                    if (devKey == null) continue;
                                    foreach (var inst in devKey.GetSubKeyNames())
                                    {
                                        using (var instKey = devKey.OpenSubKey(inst))
                                        {
                                            if (instKey == null) continue;
                                            object cls = instKey.GetValue("Class");
                                            if (cls != null && cls.ToString().Equals("Display", StringComparison.OrdinalIgnoreCase))
                                            {
                                                using (var msi = instKey.OpenSubKey(@"Device Parameters\Interrupt Management\MessageSignaledInterruptProperties"))
                                                {
                                                    if (msi != null && Convert.ToInt32(msi.GetValue("MSISupported") ?? 0) == 1) return true;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    catch { }
                    return false;
                },
                NativeApply = delegate { return NativeApi.ApplyMsiModeNative(true); },
                NativeRevert = delegate { return NativeApi.ApplyMsiModeNative(false); }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.MouseKeyboardRawInput,
                Category = OptimizationCategories.GpuAndInput,
                Title = "Chuột 1:1 (Tắt gia tốc) & phản hồi bàn phím nhanh",
                Description = "Tắt Enhance Pointer Precision (tâm chuẩn 1:1), giảm Keyboard Delay về 0, tắt hộp thoại StickyKeys khi giữ Shift. Áp dụng ngay qua Win32 API.",
                Tags = new List<string> { "Raw 1:1", "Áp dụng tức thì" },
                CheckStatus = delegate
                {
                    return NativeApi.GetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseSpeed", "1") == "0"
                        && NativeApi.GetString(RegistryHive.CurrentUser, @"Control Panel\Keyboard", "KeyboardDelay", "1") == "0";
                },
                NativeApply = delegate { return NativeApi.ApplyMouseKeyboardTweaks(true); },
                NativeRevert = delegate { return NativeApi.ApplyMouseKeyboardTweaks(false); }
            });

            // 3. Mang & Do tre
            list.Add(new OptimizationItem
            {
                Id = TweakId.NetworkUdpGamingStack,
                Category = OptimizationCategories.Network,
                Title = "Tối ưu Network Stack cho UDP Valorant",
                Description = "Tắt NetworkThrottlingIndex, tối ưu SystemResponsiveness = 10, mở rộng dải cổng TCP và dọn cờ TcpAckFrequency để tránh bão ngắt gây giật ping UDP.",
                Tags = new List<string> { "Giảm Jitter/Ping", "UDP 128-tick" },
                IsFpsBoostCore = true,
                CheckStatus = delegate
                {
                    return NativeApi.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "NetworkThrottlingIndex", 10) == -1
                        && NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "Tcp1323Opts", 0) == 1;
                },
                NativeApply = delegate
                {
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "NetworkThrottlingIndex", -1);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "SystemResponsiveness", 10);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "Tcp1323Opts", 1);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "MaxUserPort", 65534);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "TcpTimedWaitDelay", 30);
                    try
                    {
                        using (var baseKey = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64))
                        using (var ifKey = baseKey.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces", true))
                        {
                            if (ifKey != null)
                            {
                                foreach (var sub in ifKey.GetSubKeyNames())
                                {
                                    using (var subDev = ifKey.OpenSubKey(sub, true))
                                    {
                                        if (subDev != null)
                                        {
                                            subDev.DeleteValue("TcpAckFrequency", false);
                                            subDev.DeleteValue("TcpDelAckTicks", false);
                                        }
                                    }
                                }
                            }
                        }
                    }
                    catch { }
                    return true;
                },
                NativeRevert = delegate
                {
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "NetworkThrottlingIndex", 10);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "SystemResponsiveness", 20);
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "Tcp1323Opts");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "MaxUserPort");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "TcpTimedWaitDelay");
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.EthernetOptimization,
                Category = OptimizationCategories.Network,
                Title = "Tối ưu Card mạng dây Ethernet",
                Description = "Tắt Energy Efficient Ethernet (EEE) và Green Ethernet để chống tụt gói tin, giữ Interrupt Moderation bật để tránh bão ngắt CPU.",
                Tags = new List<string> { "LAN / Ethernet", "Chống Packet Loss" },
                CheckStatus = delegate
                {
                    try
                    {
                        using (var baseKey = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64))
                        using (var netClass = baseKey.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}"))
                        {
                            if (netClass == null) return false;
                            foreach (var sub in netClass.GetSubKeyNames())
                            {
                                int dummy;
                                if (!int.TryParse(sub, out dummy)) continue;
                                using (var dev = netClass.OpenSubKey(sub))
                                {
                                    if (dev == null) continue;
                                    object dObj = dev.GetValue("DriverDesc");
                                    string desc = dObj != null ? dObj.ToString() : "";
                                    if (desc.IndexOf("Wi-Fi", StringComparison.OrdinalIgnoreCase) >= 0 || desc.IndexOf("Wireless", StringComparison.OrdinalIgnoreCase) >= 0) continue;
                                    object eObj = dev.GetValue("*EEE") ?? dev.GetValue("EnergyEfficientEthernet");
                                    object gObj = dev.GetValue("*GreenEthernet");
                                    if ((eObj != null && eObj.ToString() == "0") || (gObj != null && gObj.ToString() == "0")) return true;
                                }
                            }
                        }
                    }
                    catch { }
                    return false;
                },
                NativeApply = delegate
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Energy Efficient Ethernet' -DisplayValue 'Disabled' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Green Ethernet' -DisplayValue 'Disabled' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Interrupt Moderation' -DisplayValue 'Enabled' -ErrorAction SilentlyContinue }";
                    return NativeApi.RunCli("powershell.exe", "-NoProfile -NonInteractive -Command \"" + cmd + "\"", 15000);
                },
                NativeRevert = delegate
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Energy Efficient Ethernet' -DisplayValue 'Enabled' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Green Ethernet' -DisplayValue 'Enabled' -ErrorAction SilentlyContinue }";
                    return NativeApi.RunCli("powershell.exe", "-NoProfile -NonInteractive -Command \"" + cmd + "\"", 15000);
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.WifiOptimization,
                Category = OptimizationCategories.Network,
                Title = "Tối ưu Card mạng Wi-Fi",
                Description = "Đặt Transmit Power lên mức cao nhất và Roaming Aggressiveness về thấp nhất để hạn chế nhảy băng tần gây tăng ping đột ngột.",
                Tags = new List<string> { "Wi-Fi", "Chống Lag Spike" },
                CheckStatus = delegate
                {
                    try
                    {
                        using (var baseKey = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry64))
                        using (var netClass = baseKey.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}"))
                        {
                            if (netClass == null) return false;
                            foreach (var sub in netClass.GetSubKeyNames())
                            {
                                int dummy;
                                if (!int.TryParse(sub, out dummy)) continue;
                                using (var dev = netClass.OpenSubKey(sub))
                                {
                                    if (dev == null) continue;
                                    object dObj = dev.GetValue("DriverDesc");
                                    string desc = dObj != null ? dObj.ToString() : "";
                                    if (desc.IndexOf("Wi-Fi", StringComparison.OrdinalIgnoreCase) < 0 && desc.IndexOf("Wireless", StringComparison.OrdinalIgnoreCase) < 0) continue;
                                    object rObj = dev.GetValue("RoamAggressiveness") ?? dev.GetValue("RoamingSensitivity3");
                                    if (rObj != null && rObj.ToString() == "1") return true;
                                }
                            }
                        }
                    }
                    catch { }
                    return false;
                },
                NativeApply = delegate
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Roaming Aggressiveness' -DisplayValue '1. Lowest' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Transmit Power' -DisplayValue '5. Highest' -ErrorAction SilentlyContinue }";
                    return NativeApi.RunCli("powershell.exe", "-NoProfile -NonInteractive -Command \"" + cmd + "\"", 15000);
                },
                NativeRevert = delegate
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Roaming Aggressiveness' -DisplayValue '3. Medium' -ErrorAction SilentlyContinue }";
                    return NativeApi.RunCli("powershell.exe", "-NoProfile -NonInteractive -Command \"" + cmd + "\"", 15000);
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.CloudflareDns,
                Category = OptimizationCategories.Network,
                Title = "DNS Cloudflare 1.1.1.1 (kèm DoH trên Win 11)",
                Description = "Đổi DNS các card mạng đang kết nối sang 1.1.1.1 / 1.0.0.1 và cấu hình DNS over HTTPS trên Windows 11. Hoàn tác sẽ trả về DHCP tự động.",
                Tags = new List<string> { "DNS 1.1.1.1", "Tùy chọn" },
                CheckStatus = delegate { return NativeApi.IsCloudflareDnsActive(); },
                NativeApply = delegate { return NativeApi.SetCloudflareDns(true); },
                NativeRevert = delegate { return NativeApi.ResetDnsToDefault(); }
            });

            // 4. He thong & Windows
            list.Add(new OptimizationItem
            {
                Id = TweakId.VanguardHypervisorProtect,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Bảo toàn Hypervisor cho Riot Vanguard",
                Description = "Đặt hypervisorlaunchtype auto để đảm bảo Riot Vanguard (vgc/vgk) chạy ổn định, phòng lỗi VAN9005 và VAN1067 trên Windows 11.",
                Tags = new List<string> { "An toàn Vanguard", "Chống VAN9005" },
                CheckStatus = delegate
                {
                    return NativeApi.KeyExists(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Hypervisor") ||
                           NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 0) == 1;
                },
                NativeApply = delegate { return NativeApi.RunCli("bcdedit.exe", "/set hypervisorlaunchtype auto", 15000); }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.BackgroundServicesDebloat,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Tắt dịch vụ nền dư thừa & chặn tự reboot Update",
                Description = "Vô hiệu hóa DiagTrack, SysMain, MapsBroker, Xbox DVR nền và chặn Windows Update tự khởi động lại khi đang chơi. Tuyệt đối không đụng vgc/vgk.",
                Tags = new List<string> { "Nhẹ RAM/CPU nền", "Không đụng Vanguard" },
                CheckStatus = delegate { return NativeApi.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU", "NoAutoRebootWithLoggedOnUsers", 0) == 1; },
                NativeApply = delegate
                {
                    string[] services = new string[] { "DiagTrack", "dmwappushservice", "SysMain", "lfsvc", "MapsBroker", "PcaSvc", "RemoteRegistry", "WalletService", "BcastDVRUserService" };
                    foreach (var s in services)
                    {
                        NativeApi.StopService(s);
                        NativeApi.SetServiceStartup(s, "disabled");
                    }
                    NativeApi.SetServiceStartup("WSearch", "delayed-auto");
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU", "NoAutoRebootWithLoggedOnUsers", 1);
                    return true;
                },
                NativeRevert = delegate
                {
                    foreach (var s in new string[] { "SysMain", "DiagTrack", "PcaSvc" })
                    {
                        NativeApi.SetServiceStartup(s, "auto");
                        NativeApi.StartService(s);
                    }
                    NativeApi.SetServiceStartup("MapsBroker", "delayed-auto");
                    foreach (var s in new string[] { "dmwappushservice", "lfsvc", "WalletService", "BcastDVRUserService" })
                    {
                        NativeApi.SetServiceStartup(s, "demand");
                    }
                    NativeApi.SetServiceStartup("RemoteRegistry", "disabled");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU", "NoAutoRebootWithLoggedOnUsers");
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.ScheduledTasksCleanup,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Tắt tác vụ chẩn đoán nền (Scheduled Tasks)",
                Description = "Tắt các tác vụ tự chạy nền DiskDiagnostic, ProgramDataUpdater, Autochk Proxy và CEIP tránh tăng Disk/CPU đột ngột khi đang bắn.",
                Tags = new List<string> { "Giảm tải SSD", "Tắt CEIP" },
                CheckStatus = delegate { return NativeApi.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\SQMClient\Windows", "CEIPEnable", 1) == 0; },
                NativeApply = delegate
                {
                    string[] tasks = new string[]
                    {
                        @"\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
                        @"\Microsoft\Windows\Application Experience\ProgramDataUpdater",
                        @"\Microsoft\Windows\Autochk\Proxy",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
                    };
                    foreach (var t in tasks) NativeApi.SetScheduledTaskState(t, false);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\SQMClient\Windows", "CEIPEnable", 0);
                    return true;
                },
                NativeRevert = delegate
                {
                    string[] tasks = new string[]
                    {
                        @"\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
                        @"\Microsoft\Windows\Application Experience\ProgramDataUpdater",
                        @"\Microsoft\Windows\Autochk\Proxy",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
                    };
                    foreach (var t in tasks) NativeApi.SetScheduledTaskState(t, true);
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\SQMClient\Windows", "CEIPEnable");
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.TelemetryAndCopilotDebloat,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Tắt Telemetry, Copilot, Recall & Bing Start Menu",
                Description = "Chặn tiến trình nền Copilot, Windows Recall, gợi ý quảng cáo Consumer Features và tìm kiếm web Bing trong Start Menu để giảm tải CPU/RAM.",
                Tags = new List<string> { "Giảm tiến trình nền", "Tắt Copilot/Bing" },
                CheckStatus = delegate
                {
                    return NativeApi.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableWindowsConsumerFeatures", 0) == 1
                        && NativeApi.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis", 0) == 1;
                },
                NativeApply = delegate
                {
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis", 1);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableRecall", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableRecall", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot", 1);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced", "ShowCopilotButton", 0);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Edge", "HubsSidebarEnabled", 0);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\SettingSync", "DisableSettingSync", 2);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableWindowsConsumerFeatures", 1);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableSoftLanding", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "DisableWebSearch", 1);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "BingSearchEnabled", 0);
                    return true;
                },
                NativeRevert = delegate
                {
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis");
                    NativeApi.DeleteValue(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableRecall");
                    NativeApi.DeleteValue(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableRecall");
                    NativeApi.DeleteValue(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot");
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced", "ShowCopilotButton", 1);
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Edge", "HubsSidebarEnabled");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\SettingSync", "DisableSettingSync");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableWindowsConsumerFeatures");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableSoftLanding");
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "DisableWebSearch", 0);
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "BingSearchEnabled", 1);
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.DisableTransparencyAndMenuDelay,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Tắt hiệu ứng trong suốt Windows & trễ menu",
                Description = "Tắt Acrylic/Transparency để giảm tải DWM khi Alt-Tab khỏi Valorant và đưa MenuShowDelay về 0ms. Giữ nguyên giao diện Sáng/Tối hiện tại của bạn.",
                Tags = new List<string> { "Nhẹ DWM / Alt-Tab", "Giữ nguyên Theme" },
                CheckStatus = delegate
                {
                    return NativeApi.GetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1) == 0
                        && NativeApi.GetString(RegistryHive.CurrentUser, @"Control Panel\Desktop", "MenuShowDelay", "400") == "0";
                },
                NativeApply = delegate
                {
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 0);
                    NativeApi.SetString(RegistryHive.CurrentUser, @"Control Panel\Desktop", "MenuShowDelay", "0");
                    return true;
                },
                NativeRevert = delegate
                {
                    NativeApi.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1);
                    NativeApi.SetString(RegistryHive.CurrentUser, @"Control Panel\Desktop", "MenuShowDelay", "400");
                    return true;
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.WindowsUpdateSecurityDeferral,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Hoãn cập nhật tính năng lớn Windows Update (365 ngày)",
                Description = "Giữ nhận bản vá bảo mật định kỳ nhưng hoãn các bản nâng cấp phiên bản Windows lớn 365 ngày để tránh lỗi driver/tụt FPS đột ngột.",
                Tags = new List<string> { "Ổn định hệ thống", "Vẫn nhận vá bảo mật" },
                CheckStatus = delegate { return NativeApi.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdates", 0) == 1; },
                NativeApply = delegate
                {
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdates", 1);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdatesPeriodInDays", 365);
                    NativeApi.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferQualityUpdatesPeriodInDays", 4);
                    return true;
                },
                NativeRevert = delegate
                {
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdates");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdatesPeriodInDays");
                    NativeApi.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferQualityUpdatesPeriodInDays");
                    return true;
                }
            });

            return list;
        }
    }

    public class AppViewModel : INotifyPropertyChanged
    {
        private readonly Dispatcher _dispatcher;
        private readonly ObservableCollection<OptimizationItem> _items;
        private readonly ICollectionView _filteredItems;
        private string _selectedCategory;
        private string _searchText;
        private double _progressValue;
        private string _progressText;
        private string _currentStepText;
        private bool _isRunning;
        private bool _isSpecsPopupOpen;
        private bool _isFpsBoostActive;
        private bool _isVanguardSafeMode;
        private HardwareSpecs _hardware;
        private string _ramSummaryText;
        private int _gridColumns;

        public ObservableCollection<OptimizationItem> Items { get { return _items; } }
        public ICollectionView FilteredItems { get { return _filteredItems; } }
        public ObservableCollection<CategoryNavItem> CategoryNavItems { get; private set; }
        public HardwareSpecs Hardware { get { return _hardware; } }

        public AppViewModel(Dispatcher dispatcher)
        {
            _dispatcher = dispatcher;
            _selectedCategory = OptimizationCategories.All;
            _searchText = "";
            _progressText = "Sẵn sàng";
            _currentStepText = "Chọn các mục cần thiết rồi nhấn \"Áp dụng tối ưu\" hoặc bật Chế độ thi đấu Valorant.";
            _isVanguardSafeMode = true;
            _gridColumns = 2;

            _hardware = HardwareDetector.Detect();
            UpdateRamSummaryFromSpecs();

            _items = new ObservableCollection<OptimizationItem>(TweakCatalog.BuildItems(_hardware));
            foreach (var item in _items)
            {
                item.PropertyChanged += delegate(object s, PropertyChangedEventArgs e)
                {
                    if (e.PropertyName == "IsSelected" || e.PropertyName == "Status" || e.PropertyName == "IsApplied")
                        RefreshSummaryProperties();
                };
            }

            EnforceVanguardSelectionRule();

            CategoryNavItems = new ObservableCollection<CategoryNavItem>
            {
                new CategoryNavItem { Key = OptimizationCategories.All, Label = "Tất cả mục", IconGeometry = Geometry.Parse("M3,3 H10 V10 H3 Z M14,3 H21 V10 H14 Z M3,14 H10 V21 H3 Z M14,14 H21 V21 H14 Z"), IsActive = true },
                new CategoryNavItem { Key = OptimizationCategories.CpuAndPower, Label = "CPU & Nguồn", IconGeometry = Geometry.Parse("M9,3 V5 M15,3 V5 M9,19 V21 M15,19 V21 M3,9 H5 M3,15 H5 M19,9 H21 M19,15 H21 M6,6 H18 V18 H6 Z M10,10 H14 V14 H10 Z") },
                new CategoryNavItem { Key = OptimizationCategories.GpuAndInput, Label = "Đồ họa & Chuột", IconGeometry = Geometry.Parse("M3,5 H21 V16 H3 Z M8,20 H16 M12,16 V20") },
                new CategoryNavItem { Key = OptimizationCategories.Network, Label = "Mạng & Độ trễ", IconGeometry = Geometry.Parse("M4,18 V14 M9,18 V10 M14,18 V7 M19,18 V4") },
                new CategoryNavItem { Key = OptimizationCategories.SystemAndWindows, Label = "Hệ thống & Windows", IconGeometry = Geometry.Parse("M12,3 L19,6 V12 C19,16.5 15.9,19.8 12,21 C8.1,19.8 5,16.5 5,12 V6 Z") }
            };

            _filteredItems = CollectionViewSource.GetDefaultView(_items);
            _filteredItems.Filter = FilterItem;

            RefreshCategoryCounters();
            RefreshSummaryProperties();
        }

        private void OnUi(Action action)
        {
            if (_dispatcher == null || _dispatcher.CheckAccess()) action();
            else _dispatcher.BeginInvoke(action);
        }

        public string SelectedCategory
        {
            get { return _selectedCategory; }
            set
            {
                if (_selectedCategory != value)
                {
                    _selectedCategory = value;
                    foreach (var nav in CategoryNavItems)
                        nav.IsActive = nav.Key.Equals(value, StringComparison.OrdinalIgnoreCase);
                    OnPropertyChanged("SelectedCategory");
                    OnPropertyChanged("CurrentSectionTitle");
                    _filteredItems.Refresh();
                    OnPropertyChanged("HasNoResults");
                }
            }
        }

        public string CurrentSectionTitle
        {
            get { return _selectedCategory == OptimizationCategories.All ? "Tất cả mục tối ưu Valorant" : _selectedCategory; }
        }

        public string SearchText
        {
            get { return _searchText; }
            set
            {
                string safe = value ?? "";
                if (_searchText != safe)
                {
                    _searchText = safe;
                    OnPropertyChanged("SearchText");
                    OnPropertyChanged("HasSearchText");
                    _filteredItems.Refresh();
                    OnPropertyChanged("HasNoResults");
                }
            }
        }

        public bool HasSearchText { get { return !string.IsNullOrWhiteSpace(_searchText); } }
        public bool HasNoResults { get { return _filteredItems.IsEmpty; } }

        public string RamSummaryText
        {
            get { return _ramSummaryText; }
            set { if (_ramSummaryText != value) { _ramSummaryText = value; OnPropertyChanged("RamSummaryText"); } }
        }

        public double ProgressValue
        {
            get { return _progressValue; }
            set { if (Math.Abs(_progressValue - value) > 0.01) { _progressValue = value; OnPropertyChanged("ProgressValue"); } }
        }

        public string ProgressText
        {
            get { return _progressText; }
            set { if (_progressText != value) { _progressText = value; OnPropertyChanged("ProgressText"); } }
        }

        public string CurrentStepText
        {
            get { return _currentStepText; }
            set { if (_currentStepText != value) { _currentStepText = value; OnPropertyChanged("CurrentStepText"); } }
        }

        public bool IsRunning
        {
            get { return _isRunning; }
            set
            {
                if (_isRunning != value)
                {
                    _isRunning = value;
                    OnPropertyChanged("IsRunning");
                    OnPropertyChanged("IsNotRunning");
                    OnPropertyChanged("ApplyButtonText");
                    OnPropertyChanged("RevertButtonText");
                }
            }
        }

        public bool IsNotRunning { get { return !_isRunning; } }

        public bool IsSpecsPopupOpen
        {
            get { return _isSpecsPopupOpen; }
            set { if (_isSpecsPopupOpen != value) { _isSpecsPopupOpen = value; OnPropertyChanged("IsSpecsPopupOpen"); } }
        }

        public bool IsVanguardSafeMode
        {
            get { return _isVanguardSafeMode; }
            set
            {
                if (_isVanguardSafeMode != value)
                {
                    _isVanguardSafeMode = value;
                    OnPropertyChanged("IsVanguardSafeMode");
                    OnPropertyChanged("VanguardSafeStatusText");
                    OnPropertyChanged("VanguardSafeSubText");
                    OnPropertyChanged("VanguardAccentBrush");
                    OnPropertyChanged("VanguardPillBgBrush");
                    OnPropertyChanged("VanguardPillBorderBrush");
                    OnPropertyChanged("FpsBoostSubText");
                }
            }
        }

        public string VanguardSafeStatusText { get { return _isVanguardSafeMode ? "Đang bật" : "Đã tắt (Cẩn thận)"; } }
        public string VanguardSafeSubText { get { return _isVanguardSafeMode ? "Giữ nguyên HVCI để tránh lỗi VAN9005 / VAN1067" : "Cho phép tắt HVCI (cần kiểm tra Vanguard trên Win 11)"; } }
        public string VanguardAccentBrush { get { return _isVanguardSafeMode ? "#34C77B" : "#F59E0B"; } }
        public string VanguardPillBgBrush { get { return _isVanguardSafeMode ? "#14261E" : "#281F12"; } }
        public string VanguardPillBorderBrush { get { return _isVanguardSafeMode ? "#1F4A36" : "#5C4318"; } }

        public bool IsFpsBoostActive
        {
            get { return _isFpsBoostActive; }
            set
            {
                if (_isFpsBoostActive != value)
                {
                    _isFpsBoostActive = value;
                    OnPropertyChanged("IsFpsBoostActive");
                    OnPropertyChanged("FpsBoostStatusText");
                    OnPropertyChanged("FpsBoostSubText");
                    OnPropertyChanged("FpsBoostTrackBrush");
                    OnPropertyChanged("FpsBoostAccentBrush");
                    OnPropertyChanged("FpsBoostKnobAlignment");
                }
            }
        }

        public string FpsBoostStatusText { get { return _isFpsBoostActive ? "Đang bật" : "Đang tắt"; } }
        public string FpsBoostSubText
        {
            get
            {
                if (!_isFpsBoostActive) return "Chế độ cân bằng để làm việc mát máy";
                return _isVanguardSafeMode
                    ? "Turbo Boost + ưu tiên GPU/UDP Valorant (giữ HVCI an toàn)"
                    : "Turbo Boost + tắt HVCI + ưu tiên GPU/UDP tối đa";
            }
        }
        public string FpsBoostTrackBrush { get { return _isFpsBoostActive ? "#C8323F" : "#2B313C"; } }
        public string FpsBoostAccentBrush { get { return _isFpsBoostActive ? "#F3F4F6" : "#8A93A2"; } }
        public HorizontalAlignment FpsBoostKnobAlignment { get { return _isFpsBoostActive ? HorizontalAlignment.Right : HorizontalAlignment.Left; } }

        public int SelectedCount { get { return _items.Count(x => x.IsSelected); } }
        public int AppliedCount { get { return _items.Count(x => x.IsApplied); } }
        public int ReversibleSelectedCount { get { return _items.Count(x => x.IsSelected && x.IsReversible); } }
        public int TotalCount { get { return _items.Count; } }

        public string ApplyButtonText { get { return IsRunning ? "Đang áp dụng..." : string.Format("Áp dụng tối ưu ({0})", SelectedCount); } }
        public string RevertButtonText { get { return IsRunning ? "Đang xử lý..." : string.Format("Hoàn tác đã chọn ({0})", ReversibleSelectedCount); } }

        public int GridColumns
        {
            get { return _gridColumns; }
            set { if (_gridColumns != value) { _gridColumns = value; OnPropertyChanged("GridColumns"); } }
        }

        public void UpdateLayoutForWidth(double width) { GridColumns = width >= 980 ? 2 : 1; }
        public void FilterByCategory(string category) { SelectedCategory = category; }
        public void ClearSearch() { SearchText = ""; }

        public void ToggleVanguardSafeMode()
        {
            if (IsRunning) return;
            IsVanguardSafeMode = !IsVanguardSafeMode;
            EnforceVanguardSelectionRule();
            var hvci = FindItem(TweakId.CoreIsolationHvci);
            if (hvci != null && !hvci.IsApplied)
                hvci.SyncScannedState(false, _isVanguardSafeMode);
        }

        public void SelectRecommendedValorant()
        {
            if (IsRunning) return;
            foreach (var item in _items)
            {
                item.IsSelected = (_isVanguardSafeMode && item.IsVanguardSensitive) ? false : item.IsRecommendedForValorant;
            }
            CurrentStepText = "Đã chọn gói tối ưu chuẩn cho VALORANT (an toàn Riot Vanguard).";
            RefreshSummaryProperties();
        }

        public void SelectAllVisible()
        {
            if (IsRunning) return;
            foreach (var item in _items)
            {
                if (!FilterItem(item)) continue;
                item.IsSelected = !(_isVanguardSafeMode && item.IsVanguardSensitive);
            }
            RefreshSummaryProperties();
        }

        public void DeselectAllVisible()
        {
            if (IsRunning) return;
            foreach (var item in _items)
            {
                if (!FilterItem(item)) continue;
                item.IsSelected = false;
            }
            RefreshSummaryProperties();
        }

        public void OpenSpecsPopup()
        {
            IsSpecsPopupOpen = true;
            Task.Factory.StartNew(delegate
            {
                var latest = HardwareDetector.Detect();
                OnUi(delegate
                {
                    _hardware = latest;
                    UpdateRamSummaryFromSpecs();
                    OnPropertyChanged("Hardware");
                });
            });
        }

        public void CloseSpecsPopup() { IsSpecsPopupOpen = false; }

        public void ScanSystemStateSync()
        {
            var states = new Dictionary<TweakId, bool>();
            foreach (var item in _items)
            {
                bool applied = false;
                if (item.CheckStatus != null)
                {
                    try { applied = item.CheckStatus(); } catch { }
                }
                states[item.Id] = applied;
            }
            int quantum = NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 2);
            bool powerOk = NativeApi.IsPowerPlanOptimized();
            var mem = NativeApi.GetMemorySnapshotMb();

            foreach (var item in _items)
            {
                bool applied;
                if (states.TryGetValue(item.Id, out applied))
                    item.SyncScannedState(applied, _isVanguardSafeMode && item.IsVanguardSensitive);
            }
            IsFpsBoostActive = (quantum == 38 && powerOk);
            UpdateRamSummary(mem.AvailableMb, mem.TotalMb);
            RefreshCategoryCounters();
            RefreshSummaryProperties();
            ProgressText = string.Format("Đã quét xong • {0}/{1} mục đang bật tối ưu", AppliedCount, TotalCount);
        }

        public void ScanSystemStateAsync()
        {
            if (IsRunning) return;
            ProgressText = "Đang kiểm tra trạng thái Windows...";
            var snapshot = _items.ToList();

            Task.Factory.StartNew(delegate
            {
                var states = new Dictionary<TweakId, bool>();
                foreach (var item in snapshot)
                {
                    bool applied = false;
                    if (item.CheckStatus != null)
                    {
                        try { applied = item.CheckStatus(); } catch { }
                    }
                    states[item.Id] = applied;
                }
                int quantum = NativeApi.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 2);
                bool powerOk = NativeApi.IsPowerPlanOptimized();
                var mem = NativeApi.GetMemorySnapshotMb();

                OnUi(delegate
                {
                    foreach (var item in _items)
                    {
                        bool applied;
                        if (states.TryGetValue(item.Id, out applied))
                            item.SyncScannedState(applied, _isVanguardSafeMode && item.IsVanguardSensitive);
                    }
                    IsFpsBoostActive = (quantum == 38 && powerOk);
                    UpdateRamSummary(mem.AvailableMb, mem.TotalMb);
                    RefreshCategoryCounters();
                    RefreshSummaryProperties();
                    ProgressText = string.Format("Đã quét xong • {0}/{1} mục đang bật tối ưu", AppliedCount, TotalCount);
                });
            });
        }

        public void ApplySelectedAsync()
        {
            if (IsRunning) return;
            var selected = _items.Where(x => x.IsSelected).ToList();
            if (selected.Count == 0)
            {
                CurrentStepText = "Chưa có mục nào được chọn. Hãy đánh dấu ít nhất 1 mục hoặc nhấn \"Chọn chuẩn Valorant\".";
                return;
            }

            IsRunning = true;
            ProgressValue = 0;
            bool vanguardSafe = _isVanguardSafeMode;
            int total = selected.Count;
            CurrentStepText = string.Format("Đang áp dụng {0} mục đã chọn...", total);

            Task.Factory.StartNew(delegate
            {
                int processed = 0, succeeded = 0, failed = 0, protectedSkipped = 0;
                bool requiresRestart = false;

                foreach (var item in selected)
                {
                    var current = item;
                    if (vanguardSafe && current.IsVanguardSensitive)
                    {
                        protectedSkipped++;
                        processed++;
                        int pSnap = processed;
                        OnUi(delegate
                        {
                            current.Status = OptimizationStatus.Protected;
                            ProgressValue = Math.Round((double)pSnap / total * 100, 0);
                            ProgressText = string.Format("Tiến độ: {0}/{1} mục", pSnap, total);
                        });
                        continue;
                    }

                    int idx = processed + 1;
                    OnUi(delegate
                    {
                        current.Status = OptimizationStatus.Running;
                        CurrentStepText = string.Format("[{0}/{1}] {2}", idx, total, current.Title);
                    });

                    bool ok = false;
                    if (current.NativeApply != null)
                    {
                        try { ok = current.NativeApply(); } catch { ok = false; }
                    }

                    if (ok)
                    {
                        succeeded++;
                        if (current.RequiresRestart) requiresRestart = true;
                    }
                    else failed++;

                    processed++;
                    int pDone = processed;
                    bool okSnap = ok;
                    OnUi(delegate
                    {
                        current.Status = okSnap ? OptimizationStatus.Success : OptimizationStatus.Failed;
                        ProgressValue = Math.Round((double)pDone / total * 100, 0);
                        ProgressText = string.Format("Tiến độ: {0}/{1} mục ({2:0}%)", pDone, total, ProgressValue);
                    });
                }

                NativeApi.CleanStandbyMemory();
                var memAfter = NativeApi.GetMemorySnapshotMb();

                OnUi(delegate
                {
                    UpdateRamSummary(memAfter.AvailableMb, memAfter.TotalMb);
                    RefreshCategoryCounters();
                    RefreshSummaryProperties();
                    string restartHint = requiresRestart ? " Khởi động lại máy để toàn bộ thay đổi có hiệu lực." : "";
                    string failHint = failed > 0 ? string.Format(" ({0} mục không áp dụng được trên máy này)", failed) : "";
                    string protectHint = protectedSkipped > 0 ? string.Format(" • Bỏ qua {0} mục bảo vệ Vanguard", protectedSkipped) : "";
                    CurrentStepText = string.Format("Hoàn tất: áp dụng thành công {0}/{1} mục{2}{3}.{4}", succeeded, total, failHint, protectHint, restartHint);
                    ProgressText = string.Format("Đã tối ưu {0}/{1} mục trên hệ thống", AppliedCount, TotalCount);
                    IsRunning = false;
                });
            });
        }

        public void RevertSelectedAsync()
        {
            if (IsRunning) return;
            var selected = _items.Where(x => x.IsSelected && x.IsReversible).ToList();
            if (selected.Count == 0)
            {
                CurrentStepText = "Không có mục nào hỗ trợ hoàn tác trong danh sách đang chọn.";
                return;
            }

            IsRunning = true;
            ProgressValue = 0;
            int total = selected.Count;
            CurrentStepText = string.Format("Đang hoàn tác {0} mục về mặc định Windows...", total);

            Task.Factory.StartNew(delegate
            {
                int processed = 0, reverted = 0;
                foreach (var item in selected)
                {
                    var current = item;
                    int idx = processed + 1;
                    OnUi(delegate
                    {
                        current.Status = OptimizationStatus.Running;
                        CurrentStepText = string.Format("[Hoàn tác {0}/{1}] {2}", idx, total, current.Title);
                    });

                    bool ok = false;
                    if (current.NativeRevert != null)
                    {
                        try { ok = current.NativeRevert(); } catch { ok = false; }
                    }
                    if (ok) reverted++;
                    processed++;
                    int pDone = processed;
                    bool okSnap = ok;
                    OnUi(delegate
                    {
                        current.Status = okSnap ? OptimizationStatus.Reverted : OptimizationStatus.Failed;
                        ProgressValue = Math.Round((double)pDone / total * 100, 0);
                        ProgressText = string.Format("Hoàn tác: {0}/{1} mục ({2:0}%)", pDone, total, ProgressValue);
                    });
                }

                OnUi(delegate
                {
                    RefreshCategoryCounters();
                    RefreshSummaryProperties();
                    CurrentStepText = string.Format("Đã hoàn tác {0}/{1} mục về mặc định Windows.", reverted, total);
                    ProgressText = string.Format("Còn {0}/{1} mục đang bật tối ưu", AppliedCount, TotalCount);
                    IsRunning = false;
                });
            });
        }

        public void RevertSingleItemAsync(OptimizationItem item)
        {
            if (item == null || !item.IsReversible || IsRunning) return;
            IsRunning = true;
            item.Status = OptimizationStatus.Running;
            CurrentStepText = "Đang hoàn tác: " + item.Title;

            Task.Factory.StartNew(delegate
            {
                bool ok = false;
                try { ok = item.NativeRevert(); } catch { ok = false; }
                OnUi(delegate
                {
                    item.Status = ok ? OptimizationStatus.Reverted : OptimizationStatus.Failed;
                    RefreshCategoryCounters();
                    RefreshSummaryProperties();
                    CurrentStepText = ok
                        ? "Đã hoàn tác \"" + item.Title + "\" về mặc định Windows."
                        : "Không thể hoàn tác \"" + item.Title + "\". Hãy kiểm tra quyền Administrator.";
                    IsRunning = false;
                });
            });
        }

        public void ToggleFpsBoostAsync()
        {
            if (IsRunning) return;
            IsRunning = true;
            bool willEnable = !IsFpsBoostActive;
            bool vanguardSafe = _isVanguardSafeMode;
            ProgressValue = 25;

            if (willEnable)
            {
                CurrentStepText = "Đang bật chế độ thi đấu VALORANT...";
                ProgressText = vanguardSafe
                    ? "Turbo Boost, CPU Quantum 38, MMCSS High, tắt GameDVR & giữ HVCI cho Vanguard"
                    : "Turbo Boost, CPU Quantum 38, MMCSS High, tắt GameDVR & tắt HVCI";

                TweakId[] coreIds = new TweakId[]
                {
                    TweakId.PowerPlanTurbo, TweakId.CpuQuantum, TweakId.CpuPowerThrottling,
                    TweakId.GraphicsHagsAndGameDvr, TweakId.ValorantDedicatedGpu,
                    TweakId.MmcssGamingPriority, TweakId.NetworkUdpGamingStack
                };

                Task.Factory.StartNew(delegate
                {
                    var map = new Dictionary<TweakId, bool>();
                    var hvci = FindItem(TweakId.CoreIsolationHvci);
                    if (hvci != null)
                    {
                        if (vanguardSafe)
                        {
                            if (hvci.NativeRevert != null) hvci.NativeRevert();
                            map[TweakId.CoreIsolationHvci] = false;
                        }
                        else
                        {
                            map[TweakId.CoreIsolationHvci] = hvci.NativeApply != null && hvci.NativeApply();
                        }
                    }

                    foreach (var id in coreIds)
                    {
                        var it = FindItem(id);
                        if (it != null && it.NativeApply != null)
                            map[id] = it.NativeApply();
                    }

                    NativeApi.StopService("BcastDVRUserService");
                    NativeApi.CleanStandbyMemory();
                    var mem = NativeApi.GetMemorySnapshotMb();

                    OnUi(delegate
                    {
                        foreach (var kv in map)
                        {
                            var it = FindItem(kv.Key);
                            if (it == null) continue;
                            if (kv.Key == TweakId.CoreIsolationHvci && vanguardSafe)
                                it.Status = OptimizationStatus.Protected;
                            else
                                it.Status = kv.Value ? OptimizationStatus.Success : OptimizationStatus.Failed;
                        }
                        UpdateRamSummary(mem.AvailableMb, mem.TotalMb);
                        IsFpsBoostActive = true;
                        ProgressValue = 100;
                        RefreshCategoryCounters();
                        RefreshSummaryProperties();
                        CurrentStepText = vanguardSafe
                            ? "Đã bật chế độ thi đấu VALORANT (An toàn Vanguard). Sẵn sàng vào trận."
                            : "Đã bật chế độ thi đấu VALORANT tối đa (đã tắt HVCI — cần khởi động lại máy).";
                        ProgressText = string.Format("Đang tối ưu {0}/{1} mục", AppliedCount, TotalCount);
                        IsRunning = false;
                    });
                });
            }
            else
            {
                CurrentStepText = "Đang đưa máy về chế độ cân bằng làm việc...";
                ProgressText = "Khôi phục gói nguồn Balanced, CPU mặc định và bật lại HVCI bảo mật";

                Task.Factory.StartNew(delegate
                {
                    TweakId[] ids = new TweakId[] { TweakId.CoreIsolationHvci, TweakId.PowerPlanTurbo, TweakId.CpuQuantum, TweakId.CpuPowerThrottling };
                    foreach (var id in ids)
                    {
                        var it = FindItem(id);
                        if (it != null && it.NativeRevert != null) it.NativeRevert();
                    }

                    OnUi(delegate
                    {
                        foreach (var id in ids)
                        {
                            var it = FindItem(id);
                            if (it != null) it.Status = OptimizationStatus.Reverted;
                        }
                        IsFpsBoostActive = false;
                        ProgressValue = 100;
                        RefreshCategoryCounters();
                        RefreshSummaryProperties();
                        CurrentStepText = "Đã tắt chế độ thi đấu: CPU về cân bằng mát máy, vẫn giữ các tối ưu nền khác.";
                        ProgressText = string.Format("Còn {0}/{1} mục đang bật tối ưu", AppliedCount, TotalCount);
                        IsRunning = false;
                    });
                });
            }
        }

        public void PurgeRamInstantlyAsync()
        {
            if (IsRunning) return;
            IsRunning = true;
            ProgressValue = 30;
            CurrentStepText = "Đang xả bộ nhớ chờ (Standby List) an toàn cho Vanguard...";
            ProgressText = "Không can thiệp Working Set của Riot Vanguard";

            Task.Factory.StartNew(delegate
            {
                var stats = NativeApi.PurgeRamDetailed();
                OnUi(delegate
                {
                    UpdateRamSummary(stats.AvailableAfterMb, stats.TotalMemoryMb);
                    ProgressValue = 100;
                    CurrentStepText = stats.FreedMb > 0
                        ? string.Format("Đã giải phóng thêm {0:N0} MB RAM (Khả dụng: {1:N0} MB).", stats.FreedMb, stats.AvailableAfterMb)
                        : string.Format("RAM đang ở trạng thái gọn nhất (Khả dụng: {0:N0} MB).", stats.AvailableAfterMb);
                    ProgressText = "Hoàn tất dọn Standby RAM";
                    IsRunning = false;
                });
            });
        }

        public void CreateRestorePointAsync()
        {
            if (IsRunning) return;
            IsRunning = true;
            ProgressValue = 25;
            CurrentStepText = "Đang tạo System Restore Point trên ổ C:...";
            ProgressText = "Thao tác có thể mất 10-30 giây";

            const string script =
                "$ProgressPreference = 'SilentlyContinue'\n" +
                "Set-Service -Name vss -StartupType Manual -ErrorAction SilentlyContinue\n" +
                "Start-Service -Name vss -ErrorAction SilentlyContinue\n" +
                "Enable-ComputerRestore -Drive 'C:\\' -ErrorAction SilentlyContinue\n" +
                "Checkpoint-Computer -Description 'Truoc_Khi_Toi_Uu_Valorant' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop\n";

            Task.Factory.StartNew(delegate
            {
                bool ok = NativeApi.RunEncodedPowerShell(script, 90000);
                OnUi(delegate
                {
                    ProgressValue = 100;
                    CurrentStepText = ok
                        ? "Đã tạo điểm khôi phục 'Truoc_Khi_Toi_Uu_Valorant' trên ổ C:."
                        : "Không thể tạo Restore Point (Windows chỉ cho phép tạo 1 điểm mới mỗi 24 giờ hoặc System Protection bị khóa).";
                    ProgressText = ok ? "Đã lưu điểm khôi phục an toàn" : "Tạo điểm khôi phục chưa hoàn tất";
                    IsRunning = false;
                });
            });
        }

        public void CleanTempAndDismAsync()
        {
            if (IsRunning) return;
            IsRunning = true;
            ProgressValue = 20;
            CurrentStepText = "Đang dọn thư mục Temp, cache Windows Update và chạy DISM Cleanup...";
            ProgressText = "Quá trình DISM có thể mất 1-2 phút, vui lòng đợi";

            const string script =
                "$ProgressPreference = 'SilentlyContinue'\n" +
                "Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue\n" +
                "Stop-Service -Name bits -Force -ErrorAction SilentlyContinue\n" +
                "Get-ChildItem -Path 'C:\\Windows\\SoftwareDistribution\\Download' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue\n" +
                "Get-ChildItem -Path $env:TEMP -Exclude '.net*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue\n" +
                "Get-ChildItem -Path 'C:\\Windows\\Temp' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue\n" +
                "Start-Service -Name wuauserv -ErrorAction SilentlyContinue\n" +
                "Start-Service -Name bits -ErrorAction SilentlyContinue\n" +
                "& dism.exe /Online /Cleanup-Image /StartComponentCleanup /NoRestart 2>$null | Out-Null\n" +
                "exit 0\n";

            Task.Factory.StartNew(delegate
            {
                bool ok = NativeApi.RunEncodedPowerShell(script, 240000);
                var latest = HardwareDetector.Detect();
                OnUi(delegate
                {
                    _hardware = latest;
                    OnPropertyChanged("Hardware");
                    ProgressValue = 100;
                    CurrentStepText = ok
                        ? "Hoàn tất dọn rác Temp & DISM Component Cleanup. " + _hardware.DiskDetails
                        : "Quá trình dọn rác gặp lỗi hoặc quá thời gian chờ.";
                    ProgressText = ok ? "Đã giải phóng dung lượng ổ hệ thống" : "Dọn rác chưa hoàn tất";
                    IsRunning = false;
                });
            });
        }

        private OptimizationItem FindItem(TweakId id)
        {
            return _items.FirstOrDefault(x => x.Id == id);
        }

        private void EnforceVanguardSelectionRule()
        {
            if (!_isVanguardSafeMode) return;
            foreach (var item in _items)
            {
                if (item.IsVanguardSensitive) item.IsSelected = false;
            }
        }

        private bool FilterItem(object obj)
        {
            var item = obj as OptimizationItem;
            if (item == null) return false;
            bool catMatch = _selectedCategory == OptimizationCategories.All ||
                            item.Category.Equals(_selectedCategory, StringComparison.OrdinalIgnoreCase);
            if (!catMatch) return false;
            if (string.IsNullOrWhiteSpace(_searchText)) return true;

            string q = _searchText.Trim();
            if (item.Title.IndexOf(q, StringComparison.OrdinalIgnoreCase) >= 0) return true;
            if (item.Description.IndexOf(q, StringComparison.OrdinalIgnoreCase) >= 0) return true;
            return item.Tags.Any(t => t.IndexOf(q, StringComparison.OrdinalIgnoreCase) >= 0);
        }

        private void RefreshCategoryCounters()
        {
            foreach (var nav in CategoryNavItems)
            {
                if (nav.Key == OptimizationCategories.All)
                {
                    nav.TotalCount = _items.Count;
                    nav.AppliedCount = _items.Count(x => x.IsApplied);
                }
                else
                {
                    var group = _items.Where(x => x.Category.Equals(nav.Key, StringComparison.OrdinalIgnoreCase)).ToList();
                    nav.TotalCount = group.Count;
                    nav.AppliedCount = group.Count(x => x.IsApplied);
                }
            }
        }

        private void RefreshSummaryProperties()
        {
            OnPropertyChanged("SelectedCount");
            OnPropertyChanged("AppliedCount");
            OnPropertyChanged("ReversibleSelectedCount");
            OnPropertyChanged("ApplyButtonText");
            OnPropertyChanged("RevertButtonText");
        }

        private void UpdateRamSummaryFromSpecs()
        {
            RamSummaryText = _hardware.RamSizeGb > 0
                ? string.Format("Trống {0:0.#} / {1:0.#} GB", _hardware.RamAvailableGb, _hardware.RamSizeGb)
                : "Đang đo RAM...";
        }

        private void UpdateRamSummary(ulong availMb, ulong totalMb)
        {
            if (totalMb > 0)
            {
                RamSummaryText = string.Format("Trống {0:0.#} / {1:0.#} GB", availMb / 1024.0, totalMb / 1024.0);
            }
        }

        public event PropertyChangedEventHandler PropertyChanged;
        protected void OnPropertyChanged(string name)
        {
            var handler = PropertyChanged;
            if (handler != null) handler(this, new PropertyChangedEventArgs(name));
        }
    }
}
'@

    Add-Type -TypeDefinition $csharpSource -ReferencedAssemblies @(
        'PresentationFramework',
        'PresentationCore',
        'WindowsBase',
        'System.Xaml',
        'System.Core',
        'System.Xml'
    )
}

$xamlText = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VALORANT Performance Optimizer"
        Height="800" Width="1200"
        MinHeight="680" MinWidth="960"
        WindowStartupLocation="CenterScreen"
        Background="#111317"
        Foreground="#F3F4F6"
        FontFamily="Segoe UI Variable Text, Segoe UI"
        SnapsToDevicePixels="True"
        UseLayoutRounding="True"
        TextOptions.TextFormattingMode="Display"
        TextOptions.TextRenderingMode="ClearType"
        RenderOptions.ClearTypeHint="Enabled">

    <Window.Resources>
        <BooleanToVisibilityConverter x:Key="BoolToVis"/>

        <Style x:Key="CleanFocusVisual">
            <Setter Property="Control.Template">
                <Setter.Value>
                    <ControlTemplate>
                        <Rectangle Margin="-2" RadiusX="6" RadiusY="6" Stroke="#E5E7EB" StrokeThickness="1.5" StrokeDashArray="2 2"/>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SidebarNavButton" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#A1A8B3"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Padding" Value="12,9"/>
            <Setter Property="Margin" Value="0,0,0,4"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="FocusVisualStyle" Value="{StaticResource CleanFocusVisual}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="navBg" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="3"/>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="Auto"/>
                                </Grid.ColumnDefinitions>
                                <Border x:Name="activeIndicator" Grid.Column="0" Width="3" Height="16" CornerRadius="1.5" Background="Transparent" VerticalAlignment="Center" Margin="-4,0,8,0"/>
                                <Viewbox Grid.Column="1" Width="15" Height="15" Margin="0,0,10,0" VerticalAlignment="Center">
                                    <Canvas Width="24" Height="24">
                                        <Path Data="{Binding IconGeometry}" Stroke="{TemplateBinding Foreground}" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"/>
                                    </Canvas>
                                </Viewbox>
                                <TextBlock x:Name="navLabel" Grid.Column="2" Text="{Binding Label}" FontSize="13" FontWeight="Medium" Foreground="{TemplateBinding Foreground}" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                                <Border x:Name="countPill" Grid.Column="3" Background="#1E222A" CornerRadius="4" Padding="6,2" VerticalAlignment="Center" Margin="6,0,0,0">
                                    <TextBlock Text="{Binding CountLabel}" FontSize="11" FontWeight="SemiBold" Foreground="#8A93A2"/>
                                </Border>
                            </Grid>
                        </Border>
                        <ControlTemplate.Triggers>
                            <DataTrigger Binding="{Binding IsActive}" Value="True">
                                <Setter TargetName="navBg" Property="Background" Value="#21262F"/>
                                <Setter TargetName="activeIndicator" Property="Background" Value="#C8323F"/>
                                <Setter Property="Foreground" Value="#F3F4F6"/>
                                <Setter TargetName="navLabel" Property="FontWeight" Value="SemiBold"/>
                                <Setter TargetName="countPill" Property="Background" Value="#2B313C"/>
                            </DataTrigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="navBg" Property="Background" Value="#1E232B"/>
                                <Setter Property="Foreground" Value="#F3F4F6"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SidebarUtilityButton" TargetType="Button">
            <Setter Property="Background" Value="#1B1F27"/>
            <Setter Property="Foreground" Value="#E5E7EB"/>
            <Setter Property="BorderBrush" Value="#292F3A"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="11,9"/>
            <Setter Property="Margin" Value="0,0,0,7"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="FocusVisualStyle" Value="{StaticResource CleanFocusVisual}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="7" Padding="{TemplateBinding Padding}">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#232833"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#3B4352"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#171A21"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SecondaryButton" TargetType="Button">
            <Setter Property="Background" Value="#1D2129"/>
            <Setter Property="Foreground" Value="#E5E7EB"/>
            <Setter Property="BorderBrush" Value="#2E3440"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="Medium"/>
            <Setter Property="Padding" Value="12,7"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FocusVisualStyle" Value="{StaticResource CleanFocusVisual}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#272D38"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#3F4756"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#181C23"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="AccentOutlineButton" TargetType="Button" BasedOn="{StaticResource SecondaryButton}">
            <Setter Property="Background" Value="#251A1C"/>
            <Setter Property="Foreground" Value="#F3D6D9"/>
            <Setter Property="BorderBrush" Value="#6E2A32"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#322024"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#9E3642"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="PrimaryActionButton" TargetType="Button">
            <Setter Property="Background" Value="#C8323F"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="FontSize" Value="13.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="20,10"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FocusVisualStyle" Value="{StaticResource CleanFocusVisual}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#DA3B49"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#A82632"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Background" Value="#303642"/>
                                <Setter Property="Foreground" Value="#8A93A2"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="OptimizationCardStyle" TargetType="Border">
            <Setter Property="Background" Value="#181C22"/>
            <Setter Property="BorderBrush" Value="#262C36"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="8"/>
            <Setter Property="Margin" Value="0,0,10,10"/>
            <Setter Property="Padding" Value="14,13"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Style.Triggers>
                <DataTrigger Binding="{Binding IsSelected}" Value="True">
                    <Setter Property="BorderBrush" Value="#7A2D36"/>
                    <Setter Property="Background" Value="#1C1E24"/>
                </DataTrigger>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="BorderBrush" Value="#464F5E"/>
                    <Setter Property="Background" Value="#1E232B"/>
                </Trigger>
            </Style.Triggers>
        </Style>

        <Style x:Key="CleanCheckBox" TargetType="CheckBox">
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="VerticalAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <Border x:Name="box" Width="18" Height="18" CornerRadius="4" BorderBrush="#4B5563" BorderThickness="1.5" Background="#12151B">
                            <Path x:Name="mark" Data="M3.5,9.5 L7,13 L14.5,5" Stroke="#FFFFFF" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Visibility="Collapsed" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="box" Property="Background" Value="#C8323F"/>
                                <Setter TargetName="box" Property="BorderBrush" Value="#C8323F"/>
                                <Setter TargetName="mark" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="box" Property="BorderBrush" Value="#9CA3AF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SlimScrollBarThumb" TargetType="{x:Type Thumb}">
            <Setter Property="OverridesDefaultStyle" Value="True"/>
            <Setter Property="IsTabStop" Value="False"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="{x:Type Thumb}">
                        <Border x:Name="thumbBorder" Background="#2F3643" CornerRadius="3" Margin="1"/>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="thumbBorder" Property="Background" Value="#4B5563"/>
                            </Trigger>
                            <Trigger Property="IsDragging" Value="True">
                                <Setter TargetName="thumbBorder" Property="Background" Value="#6B7280"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="{x:Type ScrollBar}">
            <Setter Property="SnapsToDevicePixels" Value="True"/>
            <Setter Property="OverridesDefaultStyle" Value="True"/>
            <Style.Triggers>
                <Trigger Property="Orientation" Value="Vertical">
                    <Setter Property="Width" Value="7"/>
                    <Setter Property="Template">
                        <Setter.Value>
                            <ControlTemplate TargetType="{x:Type ScrollBar}">
                                <Grid Background="Transparent">
                                    <Track x:Name="PART_Track" IsDirectionReversed="True">
                                        <Track.Thumb>
                                            <Thumb Style="{StaticResource SlimScrollBarThumb}"/>
                                        </Track.Thumb>
                                    </Track>
                                </Grid>
                            </ControlTemplate>
                        </Setter.Value>
                    </Setter>
                </Trigger>
            </Style.Triggers>
        </Style>
    </Window.Resources>

    <Grid>
        <Grid.ColumnDefinitions>
            <ColumnDefinition Width="252"/>
            <ColumnDefinition Width="*"/>
        </Grid.ColumnDefinitions>

        <!-- LEFT SIDEBAR -->
        <Border Grid.Column="0" Background="#15181D" BorderBrush="#232831" BorderThickness="0,0,1,0" Padding="14,16">
            <Grid>
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <StackPanel Grid.Row="0" Margin="2,0,0,18">
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Width="28" Height="28" CornerRadius="6" Background="#C8323F" Margin="0,0,10,0">
                            <Viewbox Width="16" Height="16">
                                <Canvas Width="24" Height="24">
                                    <Path Data="M4,5 L10.5,19 L13.5,19 L20,5 M8,12 H16" Stroke="#FFFFFF" StrokeThickness="2.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"/>
                                </Canvas>
                            </Viewbox>
                        </Border>
                        <StackPanel VerticalAlignment="Center">
                            <TextBlock Text="VALORANT Optimizer" FontSize="14.5" FontWeight="Bold" Foreground="#F3F4F6"/>
                            <TextBlock Text="Tối ưu Windows • v3.0" FontSize="11" Foreground="#8A93A2"/>
                        </StackPanel>
                    </StackPanel>
                </StackPanel>

                <StackPanel Grid.Row="1" Margin="0,0,0,16">
                    <TextBlock Text="DANH MỤC" FontSize="10.5" FontWeight="SemiBold" Foreground="#7A8290" Margin="8,0,0,8"/>
                    <ItemsControl x:Name="SidebarNavList" ItemsSource="{Binding CategoryNavItems}">
                        <ItemsControl.ItemTemplate>
                            <DataTemplate>
                                <Button Style="{StaticResource SidebarNavButton}" Tag="{Binding Key}"/>
                            </DataTemplate>
                        </ItemsControl.ItemTemplate>
                    </ItemsControl>
                </StackPanel>

                <StackPanel Grid.Row="2" VerticalAlignment="Top">
                    <Border BorderBrush="#232831" BorderThickness="0,1,0,0" Padding="0,14,0,0">
                        <StackPanel>
                            <TextBlock Text="BẢO TRÌ NHANH" FontSize="10.5" FontWeight="SemiBold" Foreground="#7A8290" Margin="8,0,0,8"/>

                            <Button x:Name="BtnQuickRam" Style="{StaticResource SidebarUtilityButton}" IsEnabled="{Binding IsNotRunning}" ToolTip="Xả Standby Memory tức thì (không ảnh hưởng Riot Vanguard)">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Viewbox Grid.Column="0" Width="15" Height="15" Margin="0,2,10,0" VerticalAlignment="Top">
                                        <Canvas Width="24" Height="24">
                                            <Path Data="M4,7 H20 V17 H4 Z M8,7 V4 M12,7 V4 M16,7 V4 M8,17 V20 M12,17 V20 M16,17 V20" Stroke="#34C77B" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                                        </Canvas>
                                    </Viewbox>
                                    <StackPanel Grid.Column="1">
                                        <TextBlock Text="Dọn Standby RAM" FontSize="12.5" FontWeight="SemiBold" Foreground="#F3F4F6"/>
                                        <TextBlock Text="{Binding RamSummaryText}" FontSize="11" Foreground="#8A93A2" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Button>

                            <Button x:Name="BtnCreateRestore" Style="{StaticResource SidebarUtilityButton}" IsEnabled="{Binding IsNotRunning}" ToolTip="Tạo điểm khôi phục Windows trên ổ C trước khi tinh chỉnh">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Viewbox Grid.Column="0" Width="15" Height="15" Margin="0,2,10,0" VerticalAlignment="Top">
                                        <Canvas Width="24" Height="24">
                                            <Path Data="M3,12 A9,9 0 1,0 6,5.3 L3,8 M3,3 V8 H8 M12,7 V12 L15,14" Stroke="#60A5FA" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                                        </Canvas>
                                    </Viewbox>
                                    <StackPanel Grid.Column="1">
                                        <TextBlock Text="Tạo Điểm Khôi Phục" FontSize="12.5" FontWeight="SemiBold" Foreground="#F3F4F6"/>
                                        <TextBlock Text="Sao lưu cấu hình ổ C:" FontSize="11" Foreground="#8A93A2" Margin="0,2,0,0"/>
                                    </StackPanel>
                                </Grid>
                            </Button>

                            <Button x:Name="BtnCleanTempDism" Style="{StaticResource SidebarUtilityButton}" IsEnabled="{Binding IsNotRunning}" ToolTip="Dọn Temp, cache Windows Update và chạy DISM Component Cleanup">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Viewbox Grid.Column="0" Width="15" Height="15" Margin="0,2,10,0" VerticalAlignment="Top">
                                        <Canvas Width="24" Height="24">
                                            <Path Data="M4,7 H20 M10,11 V17 M14,11 V17 M6,7 L7,19 A2,2 0 0,0 9,21 H15 A2,2 0 0,0 17,19 L18,7 M9,7 V4 H15 V7" Stroke="#A1A8B3" StrokeThickness="1.8" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                                        </Canvas>
                                    </Viewbox>
                                    <StackPanel Grid.Column="1">
                                        <TextBlock Text="Dọn Rác Temp &amp; DISM" FontSize="12.5" FontWeight="SemiBold" Foreground="#F3F4F6"/>
                                        <TextBlock Text="{Binding Hardware.DiskDetails}" FontSize="11" Foreground="#8A93A2" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                                    </StackPanel>
                                </Grid>
                            </Button>
                        </StackPanel>
                    </Border>
                </StackPanel>

                <Border Grid.Row="3" Background="#191D24" BorderBrush="#262C36" BorderThickness="1" CornerRadius="8" Padding="11,10">
                    <StackPanel>
                        <TextBlock Text="CẤU HÌNH MÁY" FontSize="10" FontWeight="SemiBold" Foreground="#7A8290" Margin="0,0,0,4"/>
                        <TextBlock Text="{Binding Hardware.CpuName}" FontSize="11.5" FontWeight="SemiBold" Foreground="#E5E7EB" TextTrimming="CharacterEllipsis"/>
                        <TextBlock Text="{Binding Hardware.GpuName}" FontSize="11" Foreground="#A1A8B3" TextTrimming="CharacterEllipsis" Margin="0,2,0,8"/>
                        <Button x:Name="BtnOpenSpecs" Style="{StaticResource SecondaryButton}" Content="Xem thông số chi tiết" Padding="8,5" FontSize="11.5"/>
                    </StackPanel>
                </Border>
            </Grid>
        </Border>

        <!-- RIGHT MAIN WORKSPACE -->
        <Grid Grid.Column="1" Margin="20,16,20,16">
            <Grid.RowDefinitions>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="Auto"/>
                <RowDefinition Height="*"/>
                <RowDefinition Height="Auto"/>
            </Grid.RowDefinitions>

            <!-- Row 0: 2 Quick Mode Cards -->
            <Grid Grid.Row="0" Margin="0,0,0,14">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="12"/>
                    <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>

                <Button x:Name="BtnToggleFpsBoost" Grid.Column="0" IsEnabled="{Binding IsNotRunning}" Cursor="Hand" FocusVisualStyle="{StaticResource CleanFocusVisual}">
                    <Button.Template>
                        <ControlTemplate TargetType="Button">
                            <Border x:Name="cardBg" Background="#181C22" BorderBrush="#272D38" BorderThickness="1" CornerRadius="9" Padding="15,12">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,12,0">
                                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                            <TextBlock Text="Chế độ Thi đấu VALORANT" FontSize="13.5" FontWeight="SemiBold" Foreground="#F3F4F6"/>
                                            <Border Background="#232833" CornerRadius="4" Padding="6,1" Margin="8,0,0,0" VerticalAlignment="Center">
                                                <TextBlock Text="{Binding FpsBoostStatusText}" FontSize="10.5" FontWeight="SemiBold" Foreground="{Binding FpsBoostAccentBrush}"/>
                                            </Border>
                                        </StackPanel>
                                        <TextBlock Text="{Binding FpsBoostSubText}" FontSize="11.5" Foreground="#8A93A2" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                                    </StackPanel>
                                    <Border Grid.Column="1" Width="44" Height="24" CornerRadius="12" Background="{Binding FpsBoostTrackBrush}" VerticalAlignment="Center" Padding="3">
                                        <Ellipse Width="18" Height="18" Fill="#FFFFFF" HorizontalAlignment="{Binding FpsBoostKnobAlignment}"/>
                                    </Border>
                                </Grid>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="cardBg" Property="Background" Value="#1E232B"/>
                                    <Setter TargetName="cardBg" Property="BorderBrush" Value="#3E4654"/>
                                </Trigger>
                                <Trigger Property="IsEnabled" Value="False">
                                    <Setter TargetName="cardBg" Property="Opacity" Value="0.55"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Button.Template>
                </Button>

                <Button x:Name="BtnToggleVanguard" Grid.Column="2" IsEnabled="{Binding IsNotRunning}" Cursor="Hand" FocusVisualStyle="{StaticResource CleanFocusVisual}">
                    <Button.Template>
                        <ControlTemplate TargetType="Button">
                            <Border x:Name="cardBg" Background="#181C22" BorderBrush="#272D38" BorderThickness="1" CornerRadius="9" Padding="15,12">
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,12,0">
                                        <TextBlock Text="Bảo vệ Riot Vanguard" FontSize="13.5" FontWeight="SemiBold" Foreground="#F3F4F6"/>
                                        <TextBlock Text="{Binding VanguardSafeSubText}" FontSize="11.5" Foreground="#8A93A2" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                                    </StackPanel>
                                    <Border Grid.Column="1" Background="{Binding VanguardPillBgBrush}" BorderBrush="{Binding VanguardPillBorderBrush}" BorderThickness="1" CornerRadius="6" Padding="10,5" VerticalAlignment="Center">
                                        <TextBlock Text="{Binding VanguardSafeStatusText}" FontSize="11.5" FontWeight="SemiBold" Foreground="{Binding VanguardAccentBrush}"/>
                                    </Border>
                                </Grid>
                            </Border>
                            <ControlTemplate.Triggers>
                                <Trigger Property="IsMouseOver" Value="True">
                                    <Setter TargetName="cardBg" Property="Background" Value="#1E232B"/>
                                    <Setter TargetName="cardBg" Property="BorderBrush" Value="#3E4654"/>
                                </Trigger>
                                <Trigger Property="IsEnabled" Value="False">
                                    <Setter TargetName="cardBg" Property="Opacity" Value="0.55"/>
                                </Trigger>
                            </ControlTemplate.Triggers>
                        </ControlTemplate>
                    </Button.Template>
                </Button>
            </Grid>

            <!-- Row 1: Search & Selection Toolbar -->
            <Grid Grid.Row="1" Margin="0,0,0,12">
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>

                <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                    <TextBlock Text="{Binding CurrentSectionTitle}" FontSize="16" FontWeight="SemiBold" Foreground="#F3F4F6" VerticalAlignment="Center" Margin="0,0,16,0"/>

                    <Border Background="#181C22" BorderBrush="#2B313C" BorderThickness="1" CornerRadius="6" Width="220" Height="32" Padding="9,0">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="Auto"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Viewbox Grid.Column="0" Width="13" Height="13" Margin="0,0,7,0" VerticalAlignment="Center">
                                <Canvas Width="24" Height="24">
                                    <Path Data="M11,4 A7,7 0 1,0 11,18 A7,7 0 1,0 11,4 Z M20,20 L16,16" Stroke="#7A8290" StrokeThickness="2" StrokeStartLineCap="Round"/>
                                </Canvas>
                            </Viewbox>
                            <Grid Grid.Column="1" VerticalAlignment="Center">
                                <TextBox x:Name="TxtSearch"
                                         Text="{Binding SearchText, UpdateSourceTrigger=PropertyChanged}"
                                         Background="Transparent" BorderThickness="0"
                                         Foreground="#F3F4F6" CaretBrush="#F3F4F6"
                                         FontSize="12.5" VerticalContentAlignment="Center"/>
                                <TextBlock Text="Tìm mục tối ưu..." FontSize="12.5" Foreground="#6B7280" IsHitTestVisible="False" VerticalAlignment="Center">
                                    <TextBlock.Style>
                                        <Style TargetType="TextBlock">
                                            <Setter Property="Visibility" Value="Collapsed"/>
                                            <Style.Triggers>
                                                <DataTrigger Binding="{Binding Text, ElementName=TxtSearch}" Value="">
                                                    <Setter Property="Visibility" Value="Visible"/>
                                                </DataTrigger>
                                            </Style.Triggers>
                                        </Style>
                                    </TextBlock.Style>
                                </TextBlock>
                            </Grid>
                            <Button x:Name="BtnClearSearch" Grid.Column="2" Visibility="{Binding HasSearchText, Converter={StaticResource BoolToVis}}" Background="Transparent" BorderThickness="0" Cursor="Hand" Padding="4,0" ToolTip="Xóa tìm kiếm">
                                <TextBlock Text="×" FontSize="15" Foreground="#8A93A2"/>
                            </Button>
                        </Grid>
                    </Border>
                </StackPanel>

                <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                    <Button x:Name="BtnSelectPreset" Style="{StaticResource AccentOutlineButton}" Content="Chọn chuẩn Valorant" IsEnabled="{Binding IsNotRunning}" Margin="0,0,8,0"/>
                    <Button x:Name="BtnSelectAll" Style="{StaticResource SecondaryButton}" Content="Chọn tất cả" IsEnabled="{Binding IsNotRunning}" Margin="0,0,8,0"/>
                    <Button x:Name="BtnDeselectAll" Style="{StaticResource SecondaryButton}" Content="Bỏ chọn" IsEnabled="{Binding IsNotRunning}" Margin="0,0,8,0"/>
                    <Button x:Name="BtnRescan" Style="{StaticResource SecondaryButton}" Content="Quét lại" IsEnabled="{Binding IsNotRunning}"/>
                </StackPanel>
            </Grid>

            <!-- Row 2: Tweak Cards List -->
            <Grid Grid.Row="2">
                <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,2,0">
                    <ItemsControl x:Name="TweakItemsControl" ItemsSource="{Binding FilteredItems}">
                        <ItemsControl.ItemsPanel>
                            <ItemsPanelTemplate>
                                <UniformGrid Columns="{Binding GridColumns}" VerticalAlignment="Top"/>
                            </ItemsPanelTemplate>
                        </ItemsControl.ItemsPanel>
                        <ItemsControl.ItemTemplate>
                            <DataTemplate>
                                <Border Style="{StaticResource OptimizationCardStyle}" Tag="TweakCard">
                                    <Grid>
                                        <Grid.RowDefinitions>
                                            <RowDefinition Height="Auto"/>
                                            <RowDefinition Height="*"/>
                                            <RowDefinition Height="Auto"/>
                                        </Grid.RowDefinitions>

                                        <Grid Grid.Row="0">
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="Auto"/>
                                                <ColumnDefinition Width="*"/>
                                                <ColumnDefinition Width="Auto"/>
                                            </Grid.ColumnDefinitions>

                                            <CheckBox Grid.Column="0" Style="{StaticResource CleanCheckBox}" IsChecked="{Binding IsSelected}" IsHitTestVisible="False" Focusable="False" VerticalAlignment="Top" Margin="0,1,10,0"/>
                                            <TextBlock Grid.Column="1" Text="{Binding Title}" FontSize="13.5" FontWeight="SemiBold" Foreground="#F3F4F6" TextWrapping="Wrap" VerticalAlignment="Center"/>

                                            <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Top" Margin="8,0,0,0">
                                                <Border Background="{Binding StatusBgBrush}" BorderBrush="{Binding StatusBorderBrush}" BorderThickness="1" CornerRadius="5" Padding="7,2.5">
                                                    <TextBlock Text="{Binding StatusText}" Foreground="{Binding StatusBrush}" FontSize="10.5" FontWeight="SemiBold"/>
                                                </Border>

                                                <Button Tag="RevertSingle"
                                                        Visibility="{Binding CanRevert, Converter={StaticResource BoolToVis}}"
                                                        Margin="6,0,0,0" Cursor="Hand"
                                                        ToolTip="Hoàn tác mục này về mặc định Windows">
                                                    <Button.Template>
                                                        <ControlTemplate TargetType="Button">
                                                            <Border x:Name="rvBd" Background="#232833" BorderBrush="#363E4D" BorderThickness="1" CornerRadius="5" Padding="7,2.5">
                                                                <TextBlock Text="Hoàn tác" FontSize="10.5" FontWeight="SemiBold" Foreground="#D1D5DB"/>
                                                            </Border>
                                                            <ControlTemplate.Triggers>
                                                                <Trigger Property="IsMouseOver" Value="True">
                                                                    <Setter TargetName="rvBd" Property="Background" Value="#2E3542"/>
                                                                    <Setter TargetName="rvBd" Property="BorderBrush" Value="#525C70"/>
                                                                </Trigger>
                                                            </ControlTemplate.Triggers>
                                                        </ControlTemplate>
                                                    </Button.Template>
                                                </Button>
                                            </StackPanel>
                                        </Grid>

                                        <TextBlock Grid.Row="1" Text="{Binding Description}" FontSize="12" Foreground="#A1A8B3" TextWrapping="Wrap" LineHeight="18" Margin="28,7,0,10"/>

                                        <ItemsControl Grid.Row="2" ItemsSource="{Binding Tags}" Margin="28,0,0,0">
                                            <ItemsControl.ItemsPanel>
                                                <ItemsPanelTemplate>
                                                    <WrapPanel Orientation="Horizontal"/>
                                                </ItemsPanelTemplate>
                                            </ItemsControl.ItemsPanel>
                                            <ItemsControl.ItemTemplate>
                                                <DataTemplate>
                                                    <Border Background="#21262F" CornerRadius="4" Padding="6,2" Margin="0,0,6,2">
                                                        <TextBlock Text="{Binding}" FontSize="10.5" Foreground="#9CA3AF"/>
                                                    </Border>
                                                </DataTemplate>
                                            </ItemsControl.ItemTemplate>
                                        </ItemsControl>
                                    </Grid>
                                </Border>
                            </DataTemplate>
                        </ItemsControl.ItemTemplate>
                    </ItemsControl>
                </ScrollViewer>

                <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center" Visibility="{Binding HasNoResults, Converter={StaticResource BoolToVis}}">
                    <TextBlock Text="Không tìm thấy mục tối ưu nào khớp từ khóa." FontSize="14" FontWeight="SemiBold" Foreground="#A1A8B3" HorizontalAlignment="Center"/>
                    <Button x:Name="BtnClearSearchEmpty" Style="{StaticResource SecondaryButton}" Content="Xóa bộ lọc tìm kiếm" Margin="0,10,0,0" HorizontalAlignment="Center"/>
                </StackPanel>
            </Grid>

            <!-- Row 3: Bottom Status & Action Bar -->
            <Border Grid.Row="3" Background="#161920" BorderBrush="#252B35" BorderThickness="1" CornerRadius="9" Padding="16,12" Margin="0,12,0,0">
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>

                    <StackPanel Grid.Column="0" VerticalAlignment="Center" Margin="0,0,20,0">
                        <TextBlock Text="{Binding CurrentStepText}" FontSize="12.5" FontWeight="Medium" Foreground="#E5E7EB" TextTrimming="CharacterEllipsis"/>
                        <Border Background="#242A34" CornerRadius="2.5" Height="5" Margin="0,8,0,6">
                            <ProgressBar Value="{Binding ProgressValue}" Maximum="100" Height="5" Background="Transparent" BorderThickness="0" Foreground="#C8323F"/>
                        </Border>
                        <TextBlock Text="{Binding ProgressText}" FontSize="11" Foreground="#8A93A2"/>
                    </StackPanel>

                    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                        <Button x:Name="BtnRevertSelected" Style="{StaticResource SecondaryButton}" Content="{Binding RevertButtonText}" IsEnabled="{Binding IsNotRunning}" Padding="14,10" FontSize="12.5" Margin="0,0,10,0"/>
                        <Button x:Name="BtnApply" Style="{StaticResource PrimaryActionButton}" Content="{Binding ApplyButtonText}" IsEnabled="{Binding IsNotRunning}"/>
                    </StackPanel>
                </Grid>
            </Border>
        </Grid>

        <!-- HARDWARE SPECS MODAL -->
        <Grid x:Name="SpecsBackdrop" Grid.ColumnSpan="2" Background="#A8000000" Visibility="{Binding IsSpecsPopupOpen, Converter={StaticResource BoolToVis}}" Panel.ZIndex="999">
            <Border x:Name="SpecsModal" Background="#181C22" BorderBrush="#2E3542" BorderThickness="1" CornerRadius="10" Width="640" HorizontalAlignment="Center" VerticalAlignment="Center" Padding="22">
                <StackPanel>
                    <Grid Margin="0,0,0,16">
                        <StackPanel>
                            <TextBlock Text="Thông số phần cứng &amp; VALORANT" FontSize="16" FontWeight="SemiBold" Foreground="#F3F4F6"/>
                            <TextBlock Text="{Binding Hardware.OsVersion}" FontSize="12" Foreground="#8A93A2" Margin="0,3,0,0"/>
                        </StackPanel>
                        <Button x:Name="BtnCloseSpecs" HorizontalAlignment="Right" VerticalAlignment="Top" Style="{StaticResource SecondaryButton}" Content="Đóng (Esc)" Padding="10,5" FontSize="11.5"/>
                    </Grid>

                    <Grid Margin="0,0,0,12">
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="Auto"/>
                        </Grid.RowDefinitions>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="10"/>
                            <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>

                        <Border Grid.Row="0" Grid.Column="0" Background="#13161C" BorderBrush="#262C36" BorderThickness="1" CornerRadius="7" Padding="12" Margin="0,0,0,10">
                            <StackPanel>
                                <TextBlock Text="BỘ XỬ LÝ (CPU)" FontSize="10.5" FontWeight="SemiBold" Foreground="#8A93A2"/>
                                <TextBlock Text="{Binding Hardware.CpuName}" FontSize="13" FontWeight="SemiBold" Foreground="#F3F4F6" TextWrapping="Wrap" Margin="0,4,0,3"/>
                                <TextBlock Text="{Binding Hardware.CpuDetails}" FontSize="11.5" Foreground="#A1A8B3" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Border>

                        <Border Grid.Row="0" Grid.Column="2" Background="#13161C" BorderBrush="#262C36" BorderThickness="1" CornerRadius="7" Padding="12" Margin="0,0,0,10">
                            <StackPanel>
                                <TextBlock Text="CARD ĐỒ HỌA (GPU)" FontSize="10.5" FontWeight="SemiBold" Foreground="#8A93A2"/>
                                <TextBlock Text="{Binding Hardware.GpuName}" FontSize="13" FontWeight="SemiBold" Foreground="#F3F4F6" TextWrapping="Wrap" Margin="0,4,0,3"/>
                                <TextBlock Text="{Binding Hardware.GpuDetails}" FontSize="11.5" Foreground="#A1A8B3" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Border>

                        <Border Grid.Row="1" Grid.Column="0" Background="#13161C" BorderBrush="#262C36" BorderThickness="1" CornerRadius="7" Padding="12">
                            <StackPanel>
                                <TextBlock Text="BỘ NHỚ RAM" FontSize="10.5" FontWeight="SemiBold" Foreground="#8A93A2"/>
                                <TextBlock Text="{Binding Hardware.RamTotal}" FontSize="13" FontWeight="SemiBold" Foreground="#F3F4F6" Margin="0,4,0,3"/>
                                <TextBlock Text="{Binding Hardware.RamDetails}" FontSize="11.5" Foreground="#A1A8B3"/>
                            </StackPanel>
                        </Border>

                        <Border Grid.Row="1" Grid.Column="2" Background="#13161C" BorderBrush="#262C36" BorderThickness="1" CornerRadius="7" Padding="12">
                            <StackPanel>
                                <TextBlock Text="Ổ HỆ THỐNG" FontSize="10.5" FontWeight="SemiBold" Foreground="#8A93A2"/>
                                <TextBlock Text="{Binding Hardware.DiskTotal}" FontSize="13" FontWeight="SemiBold" Foreground="#F3F4F6" Margin="0,4,0,3"/>
                                <TextBlock Text="{Binding Hardware.DiskDetails}" FontSize="11.5" Foreground="#A1A8B3"/>
                            </StackPanel>
                        </Border>
                    </Grid>

                    <Border Background="#13161C" BorderBrush="#262C36" BorderThickness="1" CornerRadius="7" Padding="12">
                        <StackPanel>
                            <TextBlock Text="MẠNG &amp; ĐƯỜNG DẪN VALORANT" FontSize="10.5" FontWeight="SemiBold" Foreground="#8A93A2" Margin="0,0,0,5"/>
                            <TextBlock Text="{Binding Hardware.NetworkAdapter, StringFormat='Mạng: {0}'}" FontSize="12" Foreground="#E5E7EB" TextWrapping="Wrap"/>
                            <TextBlock Text="{Binding Hardware.ValorantStatus}" FontSize="11.5" Foreground="#A1A8B3" TextWrapping="Wrap" Margin="0,4,0,0"/>
                        </StackPanel>
                    </Border>
                </StackPanel>
            </Border>
        </Grid>
    </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xamlText)
$window = [Windows.Markup.XamlReader]::Load($reader)
$vm = New-Object ValOpt.AppViewModel ($window.Dispatcher)
$window.DataContext = $vm

# Dark Windows 11 Title Bar
$window.Add_SourceInitialized({
    [ValOpt.NativeApi]::ApplyDarkTitleBar($window)
})

$window.Add_Loaded({
    $vm.UpdateLayoutForWidth($window.ActualWidth)
    $vm.ScanSystemStateAsync()
})

$window.Add_SizeChanged({
    param($s, $e)
    $vm.UpdateLayoutForWidth($e.NewSize.Width)
})

$window.Add_PreviewKeyDown({
    param($s, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::Escape -and $vm.IsSpecsPopupOpen) {
        $vm.CloseSpecsPopup()
        $e.Handled = $true
    }
})

# Sidebar category navigation
$sidebarNavList = $window.FindName('SidebarNavList')
$sidebarNavList.AddHandler(
    [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
    [System.Windows.RoutedEventHandler]{
        param($s, $e)
        $btn = $e.OriginalSource -as [System.Windows.Controls.Button]
        if ($btn -and $btn.Tag) {
            $vm.FilterByCategory([string]$btn.Tag)
        }
    }
)

# Card clicks & individual Revert clicks
$tweakItemsControl = $window.FindName('TweakItemsControl')
$tweakItemsControl.AddHandler(
    [System.Windows.Controls.Primitives.ButtonBase]::ClickEvent,
    [System.Windows.RoutedEventHandler]{
        param($s, $e)
        $btn = $e.OriginalSource -as [System.Windows.Controls.Button]
        if ($btn -and $btn.Tag -eq 'RevertSingle') {
            $e.Handled = $true
            $item = $btn.DataContext -as [ValOpt.OptimizationItem]
            if ($item) { $vm.RevertSingleItemAsync($item) }
        }
    }
)

$tweakItemsControl.AddHandler(
    [System.Windows.UIElement]::MouseLeftButtonUpEvent,
    [System.Windows.Input.MouseButtonEventHandler]{
        param($s, $e)
        if (-not $vm.IsNotRunning) { return }
        $dep = $e.OriginalSource -as [System.Windows.DependencyObject]
        while ($dep -ne $null) {
            if ($dep -is [System.Windows.Controls.Button]) { return }
            $border = $dep -as [System.Windows.Controls.Border]
            if ($border -and $border.Tag -eq 'TweakCard') {
                $item = $border.DataContext -as [ValOpt.OptimizationItem]
                if ($item) {
                    $item.IsSelected = -not $item.IsSelected
                    $e.Handled = $true
                }
                return
            }
            $dep = [System.Windows.Media.VisualTreeHelper]::GetParent($dep)
        }
    }
)

# Toolbar & Action buttons
$txtSearch = $window.FindName('TxtSearch')
$window.FindName('BtnClearSearch').Add_Click({ $vm.ClearSearch(); $txtSearch.Focus() | Out-Null })
$window.FindName('BtnClearSearchEmpty').Add_Click({ $vm.ClearSearch(); $txtSearch.Focus() | Out-Null })
$window.FindName('BtnSelectPreset').Add_Click({ $vm.SelectRecommendedValorant() })
$window.FindName('BtnSelectAll').Add_Click({ $vm.SelectAllVisible() })
$window.FindName('BtnDeselectAll').Add_Click({ $vm.DeselectAllVisible() })
$window.FindName('BtnRescan').Add_Click({ $vm.ScanSystemStateAsync() })

$window.FindName('BtnToggleFpsBoost').Add_Click({ $vm.ToggleFpsBoostAsync() })
$window.FindName('BtnToggleVanguard').Add_Click({ $vm.ToggleVanguardSafeMode() })

$window.FindName('BtnApply').Add_Click({ $vm.ApplySelectedAsync() })
$window.FindName('BtnRevertSelected').Add_Click({
    if ($vm.ReversibleSelectedCount -eq 0) {
        $vm.RevertSelectedAsync()
        return
    }
    $ans = [System.Windows.MessageBox]::Show(
        "Hoàn tác $($vm.ReversibleSelectedCount) mục đang chọn về thiết lập mặc định của Windows?",
        'Xác nhận hoàn tác',
        [System.Windows.MessageBoxButton]::YesNo,
        [System.Windows.MessageBoxImage]::Question
    )
    if ($ans -eq [System.Windows.MessageBoxResult]::Yes) {
        $vm.RevertSelectedAsync()
    }
})

# Quick maintenance utilities
$window.FindName('BtnQuickRam').Add_Click({ $vm.PurgeRamInstantlyAsync() })
$window.FindName('BtnCreateRestore').Add_Click({ $vm.CreateRestorePointAsync() })
$window.FindName('BtnCleanTempDism').Add_Click({
    $ans = [System.Windows.MessageBox]::Show(
        "Dọn sạch thư mục Temp, cache Windows Update và chạy DISM Component Cleanup?`nQuá trình có thể mất 1-2 phút.",
        'Xác nhận dọn rác hệ thống',
        [System.Windows.MessageBoxButton]::YesNo,
        [System.Windows.MessageBoxImage]::Question
    )
    if ($ans -eq [System.Windows.MessageBoxResult]::Yes) {
        $vm.CleanTempAndDismAsync()
    }
})

# Hardware Specs modal
$window.FindName('BtnOpenSpecs').Add_Click({ $vm.OpenSpecsPopup() })
$window.FindName('BtnCloseSpecs').Add_Click({ $vm.CloseSpecsPopup() })
$window.FindName('SpecsBackdrop').Add_MouseLeftButtonDown({ $vm.CloseSpecsPopup() })
$window.FindName('SpecsModal').Add_MouseLeftButtonDown({ param($s, $e); $e.Handled = $true })

if ($env:VALOPT_SELFTEST -eq '1') {
    $vm.ScanSystemStateSync()
    Write-Output "SELFTEST_OK|Items=$($vm.TotalCount)|Applied=$($vm.AppliedCount)|CPU=$($vm.Hardware.CpuName)|GPU=$($vm.Hardware.GpuName)|RAM=$($vm.RamSummaryText)|OS=$($vm.Hardware.OsVersion)|Title=$($window.Title)"
    return
}

$null = $window.ShowDialog()
