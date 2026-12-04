using Microsoft.Win32;
using PerformanceOptimizer.Models;

namespace PerformanceOptimizer.Services
{
    public static class OptimizationDataService
    {
        public static List<OptimizationItem> GetItems(HardwareSpecs? hardware = null)
        {
            hardware ??= HardwareService.DetectSpecs();
            var list = new List<OptimizationItem>();

            // ================= 1. CPU & NGUỒN =================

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
                CheckStatus = () => NativeTweakService.IsPowerPlanOptimized(hardware),
                NativeApply = () => NativeTweakService.EnsureHighPerformancePowerPlan(hardware),
                NativeRevert = NativeTweakService.RestoreBalancedPowerPlan
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.CpuQuantum,
                Category = OptimizationCategories.CpuAndPower,
                Title = "Ưu tiên cửa sổ game (Win32PrioritySeparation = 38)",
                Description = "Cấu hình bộ lập lịch CPU ưu tiên luồng của cửa sổ đang chơi (Foreground), giảm độ trễ khung hình khi combat.",
                Tags = new List<string> { "Giảm Input Lag", "CPU Scheduler" },
                IsFpsBoostCore = true,
                CheckStatus = () => NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 2) == 38,
                NativeApply = () => NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 38),
                NativeRevert = () => NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 2)
            });

            string cpuHint = hardware.IsAmdDualCcdX3D
                ? "Phát hiện AMD Dual-CCD X3D: giữ nguyên Core Parking để dồn luồng vào CCD 3D V-Cache."
                : hardware.IsIntelHybrid
                    ? "Phát hiện Intel Hybrid: giữ Power Throttling mặc định để Intel Thread Director phân đúng P-Core."
                    : "Tắt Power Throttling cho ứng dụng chạy nền/game để giữ xung CPU ổn định trong trận.";

            list.Add(new OptimizationItem
            {
                Id = TweakId.CpuPowerThrottling,
                Category = OptimizationCategories.CpuAndPower,
                Title = "Điều phối nhân CPU & Power Throttling",
                Description = cpuHint,
                Tags = new List<string>
                {
                    hardware.IsAmdDualCcdX3D ? "AMD X3D Aware" : (hardware.IsIntelHybrid ? "Intel Hybrid Aware" : "Giữ xung ổn định")
                },
                IsFpsBoostCore = true,
                CheckStatus = () =>
                {
                    int expected = hardware.IsIntelHybrid ? 0 : 1;
                    return NativeTweakService.ValueExists(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff")
                        && NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff", -1) == expected;
                },
                NativeApply = () =>
                {
                    int ptOff = hardware.IsIntelHybrid ? 0 : 1;
                    return NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff", ptOff);
                },
                NativeRevert = () => NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Power\PowerThrottling", "PowerThrottlingOff")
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
                CheckStatus = () =>
                {
                    int ntfs = NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\FileSystem", "NtfsDisableLastAccessUpdate", 0);
                    int paging = NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "DisablePagingExecutive", 0);
                    bool pagingOk = hardware.RamSizeGb < 7.5 || paging == 1;
                    return ntfs == 1 && pagingOk;
                },
                NativeApply = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "LargeSystemCache", 0);
                    int disablePaging = hardware.RamSizeGb >= 7.5 ? 1 : 0;
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "DisablePagingExecutive", disablePaging);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\FileSystem", "NtfsDisableLastAccessUpdate", 1);
                    return true;
                },
                NativeRevert = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "LargeSystemCache", 0);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management", "DisablePagingExecutive", 0);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\FileSystem", "NtfsDisableLastAccessUpdate", 0);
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
                Tags = new List<string>
                {
                    hardware.IsWindows11 ? "Cảnh báo Vanguard Win 11" : "Tùy chọn nâng cao",
                    "Cần khởi động lại"
                },
                IsVanguardSensitive = true,
                RequiresRestart = true,
                IsRecommendedForValorant = !hardware.IsWindows11,
                IsSelected = false,
                CheckStatus = () => NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 1) == 0,
                NativeApply = () => NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 0),
                NativeRevert = () => NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 1)
            });

            // ================= 2. ĐỒ HỌA & CHUỘT =================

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
                CheckStatus = () =>
                {
                    bool dvrOff = NativeTweakService.GetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_Enabled", 1) == 0
                               && NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\GameDVR", "AllowGameDVR", 1) == 0;
                    bool gameModeOn = NativeTweakService.GetDword(RegistryHive.CurrentUser, @"Software\Microsoft\GameBar", "AllowAutoGameMode", 0) == 1;
                    bool hagsOk = !hardware.HasDedicatedGpu || NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\GraphicsDrivers", "HwSchMode", 1) == 2;
                    return dvrOff && gameModeOn && hagsOk;
                },
                NativeApply = () =>
                {
                    int hwSch = hardware.HasDedicatedGpu ? 2 : 1;
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\GraphicsDrivers", "HwSchMode", hwSch);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\GameBar", "AllowAutoGameMode", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\GameBar", "AutoGameModeEnabled", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_Enabled", 0);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_FSEBehaviorMode", 0);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\GameDVR", "AppCaptureEnabled", 0);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\GameDVR", "AllowGameDVR", 0);
                    return true;
                },
                NativeRevert = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\GraphicsDrivers", "HwSchMode", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_Enabled", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"System\GameConfigStore", "GameDVR_FSEBehaviorMode", 0);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\GameDVR", "AppCaptureEnabled", 1);
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\GameDVR", "AllowGameDVR");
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
                CheckStatus = () =>
                {
                    if (!hardware.HasDedicatedGpu) return false;
                    var paths = HardwareService.FindValorantExecutablePaths();
                    if (paths.Count == 0) return false;
                    return paths.All(p => NativeTweakService.GetString(RegistryHive.CurrentUser, @"Software\Microsoft\DirectX\UserGpuPreferences", p).Contains("GpuPreference=2", StringComparison.OrdinalIgnoreCase));
                },
                NativeApply = () =>
                {
                    if (!hardware.HasDedicatedGpu) return true;
                    var paths = HardwareService.FindValorantExecutablePaths();
                    if (paths.Count == 0) return false;
                    foreach (var path in paths)
                    {
                        NativeTweakService.SetString(RegistryHive.CurrentUser, @"Software\Microsoft\DirectX\UserGpuPreferences", path, "GpuPreference=2;");
                    }
                    return true;
                },
                NativeRevert = () =>
                {
                    var paths = HardwareService.FindValorantExecutablePaths();
                    foreach (var path in paths)
                    {
                        NativeTweakService.DeleteValue(RegistryHive.CurrentUser, @"Software\Microsoft\DirectX\UserGpuPreferences", path);
                    }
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
                CheckStatus = () =>
                    NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games", "GPU Priority", 0) == 8
                    && NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games", "Priority", 0) == 6,
                NativeApply = () =>
                {
                    const string key = @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games";
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, key, "GPU Priority", 8);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, key, "Priority", 6);
                    NativeTweakService.SetString(RegistryHive.LocalMachine, key, "Scheduling Category", "High");
                    NativeTweakService.SetString(RegistryHive.LocalMachine, key, "SFIO Priority", "High");
                    return true;
                },
                NativeRevert = () =>
                {
                    const string key = @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games";
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, key, "GPU Priority", 8);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, key, "Priority", 2);
                    NativeTweakService.SetString(RegistryHive.LocalMachine, key, "Scheduling Category", "Medium");
                    NativeTweakService.SetString(RegistryHive.LocalMachine, key, "SFIO Priority", "Normal");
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
                CheckStatus = () =>
                {
                    try
                    {
                        using var pciBase = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Default);
                        using var pciKey = pciBase.OpenSubKey(@"SYSTEM\CurrentControlSet\Enum\PCI");
                        if (pciKey == null) return false;
                        foreach (var dev in pciKey.GetSubKeyNames())
                        {
                            using var devKey = pciKey.OpenSubKey(dev);
                            if (devKey == null) continue;
                            foreach (var inst in devKey.GetSubKeyNames())
                            {
                                using var instKey = devKey.OpenSubKey(inst);
                                if (instKey?.GetValue("Class")?.ToString()?.Equals("Display", StringComparison.OrdinalIgnoreCase) == true)
                                {
                                    using var msi = instKey.OpenSubKey(@"Device Parameters\Interrupt Management\MessageSignaledInterruptProperties");
                                    if (msi != null && Convert.ToInt32(msi.GetValue("MSISupported") ?? 0) == 1) return true;
                                }
                            }
                        }
                    }
                    catch { }
                    return false;
                },
                NativeApply = () => NativeTweakService.ApplyMsiModeNative(true),
                NativeRevert = () => NativeTweakService.ApplyMsiModeNative(false)
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.MouseKeyboardRawInput,
                Category = OptimizationCategories.GpuAndInput,
                Title = "Chuột 1:1 (Tắt gia tốc) & phản hồi bàn phím nhanh",
                Description = "Tắt Enhance Pointer Precision (tâm chuẩn 1:1), giảm Keyboard Delay về 0, tắt hộp thoại StickyKeys khi giữ Shift. Áp dụng ngay qua Win32 API.",
                Tags = new List<string> { "Raw 1:1", "Áp dụng tức thì" },
                CheckStatus = () =>
                    NativeTweakService.GetString(RegistryHive.CurrentUser, @"Control Panel\Mouse", "MouseSpeed", "1") == "0"
                    && NativeTweakService.GetString(RegistryHive.CurrentUser, @"Control Panel\Keyboard", "KeyboardDelay", "1") == "0",
                NativeApply = () => NativeTweakService.ApplyMouseKeyboardTweaks(true),
                NativeRevert = () => NativeTweakService.ApplyMouseKeyboardTweaks(false)
            });

            // ================= 3. MẠNG & ĐỘ TRỄ =================

            list.Add(new OptimizationItem
            {
                Id = TweakId.NetworkUdpGamingStack,
                Category = OptimizationCategories.Network,
                Title = "Tối ưu Network Stack cho UDP Valorant",
                Description = "Tắt NetworkThrottlingIndex, tối ưu SystemResponsiveness = 10, mở rộng dải cổng TCP và dọn cờ TcpAckFrequency để tránh bão ngắt gây giật ping UDP.",
                Tags = new List<string> { "Giảm Jitter/Ping", "UDP 128-tick" },
                IsFpsBoostCore = true,
                CheckStatus = () =>
                    NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "NetworkThrottlingIndex", 10) == -1
                    && NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "Tcp1323Opts", 0) == 1,
                NativeApply = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "NetworkThrottlingIndex", -1);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "SystemResponsiveness", 10);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "Tcp1323Opts", 1);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "MaxUserPort", 65534);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "TcpTimedWaitDelay", 30);

                    try
                    {
                        using var baseKey = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Default);
                        using var ifKey = baseKey.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces", true);
                        if (ifKey != null)
                        {
                            foreach (var sub in ifKey.GetSubKeyNames())
                            {
                                using var subDev = ifKey.OpenSubKey(sub, true);
                                subDev?.DeleteValue("TcpAckFrequency", false);
                                subDev?.DeleteValue("TcpDelAckTicks", false);
                            }
                        }
                    }
                    catch { }
                    return true;
                },
                NativeRevert = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "NetworkThrottlingIndex", 10);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile", "SystemResponsiveness", 20);
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "Tcp1323Opts");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "MaxUserPort");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\Tcpip\Parameters", "TcpTimedWaitDelay");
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
                CheckStatus = () =>
                {
                    try
                    {
                        using var baseKey = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Default);
                        using var netClass = baseKey.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}");
                        if (netClass == null) return false;
                        foreach (var sub in netClass.GetSubKeyNames())
                        {
                            if (!int.TryParse(sub, out _)) continue;
                            using var dev = netClass.OpenSubKey(sub);
                            if (dev == null) continue;
                            string desc = dev.GetValue("DriverDesc")?.ToString() ?? "";
                            if (desc.Contains("Wi-Fi", StringComparison.OrdinalIgnoreCase) || desc.Contains("Wireless", StringComparison.OrdinalIgnoreCase)) continue;
                            string? eee = dev.GetValue("*EEE")?.ToString() ?? dev.GetValue("EnergyEfficientEthernet")?.ToString();
                            string? green = dev.GetValue("*GreenEthernet")?.ToString();
                            if (eee == "0" || green == "0") return true;
                        }
                    }
                    catch { }
                    return false;
                },
                NativeApply = () =>
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Energy Efficient Ethernet' -DisplayValue 'Disabled' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Green Ethernet' -DisplayValue 'Disabled' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Interrupt Moderation' -DisplayValue 'Enabled' -ErrorAction SilentlyContinue }";
                    return NativeTweakService.RunCli("powershell.exe", $"-NoProfile -NonInteractive -Command \"{cmd}\"", 12000);
                },
                NativeRevert = () =>
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -notmatch 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Energy Efficient Ethernet' -DisplayValue 'Enabled' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Green Ethernet' -DisplayValue 'Enabled' -ErrorAction SilentlyContinue }";
                    return NativeTweakService.RunCli("powershell.exe", $"-NoProfile -NonInteractive -Command \"{cmd}\"", 12000);
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.WifiOptimization,
                Category = OptimizationCategories.Network,
                Title = "Tối ưu Card mạng Wi-Fi",
                Description = "Đặt Transmit Power lên mức cao nhất và Roaming Aggressiveness về thấp nhất để hạn chế nhảy băng tần gây tăng ping đột ngột.",
                Tags = new List<string> { "Wi-Fi", "Chống Lag Spike" },
                CheckStatus = () =>
                {
                    try
                    {
                        using var baseKey = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Default);
                        using var netClass = baseKey.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e972-e325-11ce-bfc1-08002be10318}");
                        if (netClass == null) return false;
                        foreach (var sub in netClass.GetSubKeyNames())
                        {
                            if (!int.TryParse(sub, out _)) continue;
                            using var dev = netClass.OpenSubKey(sub);
                            if (dev == null) continue;
                            string desc = dev.GetValue("DriverDesc")?.ToString() ?? "";
                            if (!desc.Contains("Wi-Fi", StringComparison.OrdinalIgnoreCase) && !desc.Contains("Wireless", StringComparison.OrdinalIgnoreCase)) continue;
                            string? roam = dev.GetValue("RoamAggressiveness")?.ToString() ?? dev.GetValue("RoamingSensitivity3")?.ToString();
                            if (roam == "1") return true;
                        }
                    }
                    catch { }
                    return false;
                },
                NativeApply = () =>
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Roaming Aggressiveness' -DisplayValue '1. Lowest' -ErrorAction SilentlyContinue; Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Transmit Power' -DisplayValue '5. Highest' -ErrorAction SilentlyContinue }";
                    return NativeTweakService.RunCli("powershell.exe", $"-NoProfile -NonInteractive -Command \"{cmd}\"", 12000);
                },
                NativeRevert = () =>
                {
                    string cmd = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'Wi-Fi|Wireless' } | ForEach-Object { Set-NetAdapterAdvancedProperty -Name $_.Name -DisplayName 'Roaming Aggressiveness' -DisplayValue '3. Medium' -ErrorAction SilentlyContinue }";
                    return NativeTweakService.RunCli("powershell.exe", $"-NoProfile -NonInteractive -Command \"{cmd}\"", 12000);
                }
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.CloudflareDns,
                Category = OptimizationCategories.Network,
                Title = "DNS Cloudflare 1.1.1.1 (kèm DoH trên Win 11)",
                Description = "Đổi DNS các card mạng đang kết nối sang 1.1.1.1 / 1.0.0.1 và cấu hình DNS over HTTPS trên Windows 11. Hoàn tác sẽ trả về DHCP tự động.",
                Tags = new List<string> { "DNS 1.1.1.1", "Tùy chọn" },
                CheckStatus = NativeTweakService.IsCloudflareDnsActive,
                NativeApply = () => NativeTweakService.SetCloudflareDns(true),
                NativeRevert = NativeTweakService.ResetDnsToDefault
            });

            // ================= 4. HỆ THỐNG & WINDOWS =================

            list.Add(new OptimizationItem
            {
                Id = TweakId.VanguardHypervisorProtect,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Bảo toàn Hypervisor cho Riot Vanguard",
                Description = "Đặt hypervisorlaunchtype auto để đảm bảo Riot Vanguard (vgc/vgk) chạy ổn định, phòng lỗi VAN9005 và VAN1067 trên Windows 11.",
                Tags = new List<string> { "An toàn Vanguard", "Chống VAN9005" },
                CheckStatus = () =>
                    NativeTweakService.KeyExists(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\Hypervisor") ||
                    NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity", "Enabled", 0) == 1,
                NativeApply = () => NativeTweakService.RunCli("bcdedit.exe", "/set hypervisorlaunchtype auto")
            });

            list.Add(new OptimizationItem
            {
                Id = TweakId.BackgroundServicesDebloat,
                Category = OptimizationCategories.SystemAndWindows,
                Title = "Tắt dịch vụ nền dư thừa & chặn tự reboot Update",
                Description = "Vô hiệu hóa DiagTrack, SysMain, MapsBroker, Xbox DVR nền và chặn Windows Update tự khởi động lại khi đang chơi. Tuyệt đối không đụng vgc/vgk.",
                Tags = new List<string> { "Nhẹ RAM/CPU nền", "Không đụng Vanguard" },
                CheckStatus = () => NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU", "NoAutoRebootWithLoggedOnUsers", 0) == 1,
                NativeApply = () =>
                {
                    string[] services = { "DiagTrack", "dmwappushservice", "SysMain", "lfsvc", "MapsBroker", "PcaSvc", "RemoteRegistry", "WalletService", "BcastDVRUserService" };
                    foreach (var s in services)
                    {
                        NativeTweakService.StopService(s);
                        NativeTweakService.SetServiceStartup(s, "disabled");
                    }
                    NativeTweakService.SetServiceStartup("WSearch", "delayed-auto");
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU", "NoAutoRebootWithLoggedOnUsers", 1);
                    return true;
                },
                NativeRevert = () =>
                {
                    // Khôi phục đúng kiểu khởi động mặc định chuẩn của Windows (không bật RemoteRegistry sang auto)
                    foreach (var s in new[] { "SysMain", "DiagTrack", "PcaSvc" })
                    {
                        NativeTweakService.SetServiceStartup(s, "auto");
                        NativeTweakService.StartService(s);
                    }
                    NativeTweakService.SetServiceStartup("MapsBroker", "delayed-auto");
                    foreach (var s in new[] { "dmwappushservice", "lfsvc", "WalletService", "BcastDVRUserService" })
                    {
                        NativeTweakService.SetServiceStartup(s, "demand");
                    }
                    NativeTweakService.SetServiceStartup("RemoteRegistry", "disabled");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU", "NoAutoRebootWithLoggedOnUsers");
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
                CheckStatus = () => NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\SQMClient\Windows", "CEIPEnable", 1) == 0,
                NativeApply = () =>
                {
                    string[] tasks =
                    {
                        @"\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
                        @"\Microsoft\Windows\Application Experience\ProgramDataUpdater",
                        @"\Microsoft\Windows\Autochk\Proxy",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
                    };
                    foreach (var t in tasks) NativeTweakService.SetScheduledTaskState(t, false);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\SQMClient\Windows", "CEIPEnable", 0);
                    return true;
                },
                NativeRevert = () =>
                {
                    string[] tasks =
                    {
                        @"\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector",
                        @"\Microsoft\Windows\Application Experience\ProgramDataUpdater",
                        @"\Microsoft\Windows\Autochk\Proxy",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\Consolidator",
                        @"\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
                    };
                    foreach (var t in tasks) NativeTweakService.SetScheduledTaskState(t, true);
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\SQMClient\Windows", "CEIPEnable");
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
                CheckStatus = () =>
                    NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableWindowsConsumerFeatures", 0) == 1
                    && NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis", 0) == 1,
                NativeApply = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis", 1);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableRecall", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableRecall", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot", 1);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced", "ShowCopilotButton", 0);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Edge", "HubsSidebarEnabled", 0);

                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\SettingSync", "DisableSettingSync", 2);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableWindowsConsumerFeatures", 1);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableSoftLanding", 1);

                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "DisableWebSearch", 1);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "BingSearchEnabled", 0);
                    return true;
                },
                NativeRevert = () =>
                {
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis");
                    NativeTweakService.DeleteValue(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableAIDataAnalysis");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsAI", "DisableRecall");
                    NativeTweakService.DeleteValue(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsAI", "DisableRecall");
                    NativeTweakService.DeleteValue(RegistryHive.CurrentUser, @"Software\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot", "TurnOffWindowsCopilot");
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced", "ShowCopilotButton", 1);
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Edge", "HubsSidebarEnabled");

                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\SettingSync", "DisableSettingSync");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableWindowsConsumerFeatures");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\CloudContent", "DisableSoftLanding");

                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "DisableWebSearch", 0);
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Search", "BingSearchEnabled", 1);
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
                CheckStatus = () =>
                    NativeTweakService.GetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1) == 0
                    && NativeTweakService.GetString(RegistryHive.CurrentUser, @"Control Panel\Desktop", "MenuShowDelay", "400") == "0",
                NativeApply = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 0);
                    NativeTweakService.SetString(RegistryHive.CurrentUser, @"Control Panel\Desktop", "MenuShowDelay", "0");
                    return true;
                },
                NativeRevert = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.CurrentUser, @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1);
                    NativeTweakService.SetString(RegistryHive.CurrentUser, @"Control Panel\Desktop", "MenuShowDelay", "400");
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
                CheckStatus = () => NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdates", 0) == 1,
                NativeApply = () =>
                {
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdates", 1);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdatesPeriodInDays", 365);
                    NativeTweakService.SetDword(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferQualityUpdatesPeriodInDays", 4);
                    return true;
                },
                NativeRevert = () =>
                {
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdates");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferFeatureUpdatesPeriodInDays");
                    NativeTweakService.DeleteValue(RegistryHive.LocalMachine, @"SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate", "DeferQualityUpdatesPeriodInDays");
                    return true;
                }
            });

            return list;
        }
    }
}
