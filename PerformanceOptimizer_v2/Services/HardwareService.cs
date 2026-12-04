using System.IO;
using System.Net.NetworkInformation;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.Win32;
using PerformanceOptimizer.Models;

namespace PerformanceOptimizer.Services
{
    public static class HardwareService
    {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
        private class MEMORYSTATUSEX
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

            public MEMORYSTATUSEX()
            {
                dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
            }
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool GlobalMemoryStatusEx([In, Out] MEMORYSTATUSEX lpBuffer);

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

        private static bool DetectIfLaptop()
        {
            try
            {
                if (GetSystemPowerStatus(out var sps) && sps.BatteryFlag != 128 && sps.BatteryFlag != 255)
                {
                    return true;
                }

                using var batKey = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Services\CmBatt");
                if (batKey != null) return true;
            }
            catch { }
            return false;
        }

        private static bool CheckHardwareHybridCores()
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
                            if (firstEff == 255)
                            {
                                firstEff = eff;
                            }
                            else if (eff != firstEff)
                            {
                                return true;
                            }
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

            if (upper.Contains("RTX") || upper.Contains("GTX") ||
                upper.Contains("GEFORCE") || upper.Contains("NVIDIA") ||
                vendorId.Contains("10DE", StringComparison.OrdinalIgnoreCase))
            {
                int score = 100;
                if (upper.Contains("RTX")) score += 20;
                else if (upper.Contains("GTX")) score += 10;
                return score;
            }

            if (upper.Contains("RADEON RX") || upper.Contains("RADEON PRO") ||
                upper.Contains("RX ") || vendorId.Contains("1002", StringComparison.OrdinalIgnoreCase))
            {
                return 90;
            }

            if (upper.Contains("ARC") || upper.Contains("INTEL ARC"))
            {
                return 85;
            }

            return 30;
        }

        private static string ExtractGpuName(RegistryKey devKey, out string matchingDeviceId)
        {
            matchingDeviceId = devKey.GetValue("MatchingDeviceId")?.ToString()?.Trim() ?? "";

            string name = devKey.GetValue("DriverDesc")?.ToString()?.Trim() ?? "";
            if (!string.IsNullOrEmpty(name) && !name.StartsWith("@")) return name;

            object? adapterVal = devKey.GetValue("HardwareInformation.AdapterString");
            if (adapterVal is string s && !string.IsNullOrWhiteSpace(s))
            {
                return s.Trim();
            }
            if (adapterVal is byte[] bytes && bytes.Length > 0)
            {
                try
                {
                    string sBin = System.Text.Encoding.Unicode.GetString(bytes).Trim('\0', ' ', '\r', '\n');
                    if (!string.IsNullOrWhiteSpace(sBin)) return sBin;
                }
                catch { }
            }

            string devDesc = devKey.GetValue("DeviceDesc")?.ToString()?.Trim() ?? "";
            if (!string.IsNullOrEmpty(devDesc))
            {
                int idx = devDesc.LastIndexOf(';');
                if (idx >= 0 && idx < devDesc.Length - 1)
                    devDesc = devDesc.Substring(idx + 1).Trim();
                if (!string.IsNullOrEmpty(devDesc)) return devDesc;
            }

            string prov = devKey.GetValue("ProviderName")?.ToString()?.Trim() ?? "";
            if (!string.IsNullOrEmpty(prov) &&
                (prov.Contains("NVIDIA", StringComparison.OrdinalIgnoreCase) || prov.Contains("AMD", StringComparison.OrdinalIgnoreCase)))
            {
                return prov + " Graphics";
            }

            return "";
        }

        public static List<string> FindValorantExecutablePaths()
        {
            var found = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

            void TryAdd(string? path)
            {
                if (!string.IsNullOrWhiteSpace(path) && File.Exists(path))
                {
                    found.Add(Path.GetFullPath(path));
                }
            }

            // 1. Đọc từ RiotClientInstalls.json (nguồn chính xác nhất của Riot Client)
            try
            {
                string installsJson = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData),
                    @"Riot Games\RiotClientInstalls.json");

                if (File.Exists(installsJson))
                {
                    using var doc = JsonDocument.Parse(File.ReadAllText(installsJson));
                    var root = doc.RootElement;

                    if (root.TryGetProperty("rc_live", out var rcLive) && rcLive.ValueKind == JsonValueKind.String)
                    {
                        TryAdd(rcLive.GetString());
                    }

                    if (root.TryGetProperty("associated_client", out var assoc) && assoc.ValueKind == JsonValueKind.Object)
                    {
                        foreach (var prop in assoc.EnumerateObject())
                        {
                            string baseDir = prop.Name.Replace('/', '\\');
                            if (baseDir.Contains("VALORANT", StringComparison.OrdinalIgnoreCase))
                            {
                                TryAdd(Path.Combine(baseDir, @"ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe"));
                                TryAdd(Path.Combine(baseDir, "VALORANT.exe"));
                            }
                            if (prop.Value.ValueKind == JsonValueKind.String)
                            {
                                TryAdd(prop.Value.GetString()?.Replace('/', '\\'));
                            }
                        }
                    }
                }
            }
            catch { }

            // 2. Đọc Registry Uninstall của Valorant
            try
            {
                foreach (var hive in new[] { RegistryHive.CurrentUser, RegistryHive.LocalMachine })
                {
                    using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                    using var valKey = baseKey.OpenSubKey(@"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Riot Game valorant.live");
                    string? loc = valKey?.GetValue("InstallLocation")?.ToString();
                    if (!string.IsNullOrWhiteSpace(loc))
                    {
                        TryAdd(Path.Combine(loc, @"ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe"));
                        TryAdd(Path.Combine(loc, "VALORANT.exe"));
                    }
                }
            }
            catch { }

            // 3. Quét đường dẫn phổ biến trên tất cả ổ đĩa cố định
            try
            {
                foreach (var drive in DriveInfo.GetDrives().Where(d => d.DriveType == DriveType.Fixed && d.IsReady))
                {
                    string root = drive.Name;
                    TryAdd(Path.Combine(root, @"Riot Games\VALORANT\live\ShooterGame\Binaries\Win64\VALORANT-Win64-Shipping.exe"));
                    TryAdd(Path.Combine(root, @"Riot Games\VALORANT\live\VALORANT.exe"));
                    TryAdd(Path.Combine(root, @"Riot Games\Riot Client\RiotClientServices.exe"));
                }
            }
            catch { }

            return found.ToList();
        }

        private static string DetectActiveNetworkAdapter()
        {
            try
            {
                var active = NetworkInterface.GetAllNetworkInterfaces()
                    .Where(ni => ni.OperationalStatus == OperationalStatus.Up &&
                                 (ni.NetworkInterfaceType == NetworkInterfaceType.Ethernet ||
                                  ni.NetworkInterfaceType == NetworkInterfaceType.Wireless80211))
                    .OrderByDescending(ni => ni.NetworkInterfaceType == NetworkInterfaceType.Ethernet)
                    .FirstOrDefault();

                if (active != null)
                {
                    string typeLabel = active.NetworkInterfaceType == NetworkInterfaceType.Ethernet ? "Ethernet" : "Wi-Fi";
                    return $"{active.Description} ({typeLabel})";
                }
            }
            catch { }
            return "Không có kết nối mạng vật lý đang hoạt động";
        }

        public static HardwareSpecs DetectSpecs()
        {
            var specs = new HardwareSpecs
            {
                IsLaptop = DetectIfLaptop(),
                IsWindows11 = Environment.OSVersion.Version.Build >= 22000
            };

            // 1. CPU
            try
            {
                using var cpuKey = Registry.LocalMachine.OpenSubKey(@"HARDWARE\DESCRIPTION\System\CentralProcessor\0");
                if (cpuKey != null)
                {
                    string cpuName = cpuKey.GetValue("ProcessorNameString")?.ToString()?.Trim() ?? "Bộ xử lý x64";
                    specs.CpuName = cpuName;
                    int threads = Environment.ProcessorCount;

                    specs.IsAmdProcessor = cpuName.Contains("AMD", StringComparison.OrdinalIgnoreCase) ||
                                           cpuName.Contains("Ryzen", StringComparison.OrdinalIgnoreCase) ||
                                           cpuName.Contains("Threadripper", StringComparison.OrdinalIgnoreCase) ||
                                           cpuName.Contains("Athlon", StringComparison.OrdinalIgnoreCase);

                    if (specs.IsAmdProcessor)
                    {
                        if (cpuName.Contains("7900X3D", StringComparison.OrdinalIgnoreCase) ||
                            cpuName.Contains("7950X3D", StringComparison.OrdinalIgnoreCase) ||
                            cpuName.Contains("9900X3D", StringComparison.OrdinalIgnoreCase) ||
                            cpuName.Contains("9950X3D", StringComparison.OrdinalIgnoreCase))
                        {
                            specs.IsAmdDualCcdX3D = true;
                            specs.CpuArchitectureNote = "AMD Dual-CCD 3D V-Cache";
                            specs.CpuDetails = $"{threads} luồng • Giữ Core Parking để ưu tiên CCD có V-Cache";
                        }
                        else if (cpuName.Contains("X3D", StringComparison.OrdinalIgnoreCase))
                        {
                            specs.CpuArchitectureNote = "AMD Single-CCD 3D V-Cache";
                            specs.CpuDetails = $"{threads} luồng • Tối ưu xung nhịp & L3 Cache cho Valorant";
                        }
                        else
                        {
                            specs.CpuArchitectureNote = specs.IsLaptop ? "AMD Ryzen Mobile" : "AMD Ryzen Desktop";
                            specs.CpuDetails = $"{threads} luồng • Tối ưu CPPC Boost theo cấu hình {(specs.IsLaptop ? "Laptop" : "PC")}";
                        }
                    }
                    else if (cpuName.Contains("Intel", StringComparison.OrdinalIgnoreCase) ||
                             cpuName.Contains("Core", StringComparison.OrdinalIgnoreCase))
                    {
                        bool isHybrid = CheckHardwareHybridCores();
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
                            ? $"{threads} luồng • Giữ Intel Thread Director phân luồng P-Core"
                            : $"{threads} luồng • {(specs.IsLaptop ? "Laptop" : "Desktop")} x64";
                    }
                    else
                    {
                        specs.CpuArchitectureNote = "x64";
                        specs.CpuDetails = $"{threads} luồng xử lý";
                    }
                }
            }
            catch
            {
                specs.CpuName = "Bộ xử lý x64";
                specs.CpuDetails = $"{Environment.ProcessorCount} luồng xử lý";
            }

            // 2. RAM
            try
            {
                var mem = new MEMORYSTATUSEX();
                if (GlobalMemoryStatusEx(mem))
                {
                    double totalGb = Math.Round(mem.ullTotalPhys / (1024.0 * 1024 * 1024), 1);
                    double availGb = Math.Round(mem.ullAvailPhys / (1024.0 * 1024 * 1024), 1);
                    specs.RamSizeGb = totalGb;
                    specs.RamAvailableGb = availGb;
                    specs.RamTotal = $"{totalGb:0.#} GB RAM";
                    specs.RamDetails = $"Đang trống {availGb:0.#} GB / {totalGb:0.#} GB";
                }
            }
            catch
            {
                specs.RamSizeGb = 16.0;
                specs.RamTotal = "Không xác định";
                specs.RamDetails = string.Empty;
            }

            // 3. GPU (Quét Registry nhanh, không spawn PowerShell để tránh treo khởi động)
            try
            {
                string bestGpu = "";
                int bestScore = -1;

                void ScanClassKey(string keyPath, bool nestedGuid)
                {
                    try
                    {
                        using var rootKey = Registry.LocalMachine.OpenSubKey(keyPath);
                        if (rootKey == null) return;

                        if (!nestedGuid)
                        {
                            foreach (var sub in rootKey.GetSubKeyNames())
                            {
                                if (!int.TryParse(sub, out _)) continue;
                                using var devKey = rootKey.OpenSubKey(sub);
                                if (devKey == null) continue;
                                string name = ExtractGpuName(devKey, out string matchId);
                                int score = ScoreGpu(name, matchId);
                                if (score > bestScore)
                                {
                                    bestScore = score;
                                    bestGpu = name;
                                }
                            }
                        }
                        else
                        {
                            foreach (var guidName in rootKey.GetSubKeyNames())
                            {
                                using var guidKey = rootKey.OpenSubKey(guidName);
                                if (guidKey == null) continue;
                                foreach (var sub in guidKey.GetSubKeyNames())
                                {
                                    if (!int.TryParse(sub, out _)) continue;
                                    using var devKey = guidKey.OpenSubKey(sub);
                                    if (devKey == null) continue;
                                    string name = ExtractGpuName(devKey, out string matchId);
                                    int score = ScoreGpu(name, matchId);
                                    if (score > bestScore)
                                    {
                                        bestScore = score;
                                        bestGpu = name;
                                    }
                                }
                            }
                        }
                    }
                    catch { }
                }

                ScanClassKey(@"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}", false);
                ScanClassKey(@"SYSTEM\CurrentControlSet\Control\Video", true);

                specs.HasDedicatedGpu = bestScore >= 50;
                specs.GpuName = string.IsNullOrEmpty(bestGpu) ? "Card đồ họa hệ thống" : bestGpu;
                specs.GpuDetails = specs.HasDedicatedGpu
                    ? "GPU rời (Hỗ trợ HAGS, MSI Mode & ép High Performance)"
                    : "GPU tích hợp (Giữ HAGS mặc định để tránh nghẽn RAM)";
            }
            catch
            {
                specs.GpuName = "Card đồ họa hệ thống";
                specs.GpuDetails = string.Empty;
            }

            // 4. Ổ đĩa hệ thống
            try
            {
                string sysDrive = Path.GetPathRoot(Environment.SystemDirectory) ?? "C:\\";
                var driveInfo = new DriveInfo(sysDrive);
                double totalDisk = Math.Round(driveInfo.TotalSize / (1024.0 * 1024 * 1024), 0);
                double freeDisk = Math.Round(driveInfo.AvailableFreeSpace / (1024.0 * 1024 * 1024), 0);
                specs.DiskTotal = $"Ổ {driveInfo.Name.TrimEnd('\\')} ({driveInfo.DriveFormat})";
                specs.DiskDetails = $"Còn trống {freeDisk:0} GB / {totalDisk:0} GB";
            }
            catch
            {
                specs.DiskTotal = "Ổ C:";
                specs.DiskDetails = string.Empty;
            }

            // 5. OS, Mạng & Valorant
            int build = Environment.OSVersion.Version.Build;
            string edition = "";
            try
            {
                using var rk = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Windows NT\CurrentVersion");
                edition = rk?.GetValue("ProductName")?.ToString() ?? "";
                string displayVer = rk?.GetValue("DisplayVersion")?.ToString() ?? "";
                if (build >= 22000 && edition.Contains("Windows 10", StringComparison.OrdinalIgnoreCase))
                {
                    edition = edition.Replace("Windows 10", "Windows 11", StringComparison.OrdinalIgnoreCase);
                }
                if (!string.IsNullOrEmpty(displayVer)) edition += $" {displayVer}";
            }
            catch { }

            specs.OsVersion = string.IsNullOrEmpty(edition)
                ? $"Windows {(specs.IsWindows11 ? "11" : "10")} (Build {build})"
                : $"{edition} (Build {build})";

            specs.NetworkAdapter = DetectActiveNetworkAdapter();

            var valPaths = FindValorantExecutablePaths();
            specs.ValorantPath = valPaths.FirstOrDefault(p => p.Contains("VALORANT-Win64-Shipping.exe", StringComparison.OrdinalIgnoreCase))
                                 ?? valPaths.FirstOrDefault()
                                 ?? string.Empty;

            return specs;
        }
    }
}
