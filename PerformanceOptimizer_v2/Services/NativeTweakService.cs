using System.Diagnostics;
using System.Net.NetworkInformation;
using System.Runtime.InteropServices;
using Microsoft.Win32;
using PerformanceOptimizer.Models;

namespace PerformanceOptimizer.Services
{
    public static class NativeTweakService
    {
        #region Win32 Power & Input P/Invoke
        private static Guid SubProcessorGuid = new("54533251-82be-4824-96c1-47b60b740d00");
        private static Guid ProcThrottleMaxGuid = new("bc5038f7-23e0-4960-96da-33abaf5935ec");
        private static Guid PerfBoostModeGuid = new("be337238-0d82-4146-a960-4f3749d470c7");
        private static Guid PerfEppGuid = new("36687f9e-e3a5-4dbf-b1dc-15eb381c6863");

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

        private const uint SPI_SETMOUSE = 0x0004;
        private const uint SPI_SETKEYBOARDSPEED = 0x000B;
        private const uint SPI_SETKEYBOARDDELAY = 0x0017;
        private const uint SPIF_UPDATEINIFILE_AND_SENDCHANGE = 0x0003;

        [DllImport("user32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SystemParametersInfo(uint uiAction, uint uiParam, int[] pvParam, uint fWinIni);

        [DllImport("user32.dll", SetLastError = true)]
        [return: MarshalAs(UnmanagedType.Bool)]
        private static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);

        public static uint? ReadActivePowerSettingAc(Guid settingGuid)
        {
            IntPtr pScheme = IntPtr.Zero;
            try
            {
                if (PowerGetActiveScheme(IntPtr.Zero, out pScheme) != 0 || pScheme == IntPtr.Zero)
                    return null;

                Guid scheme = Marshal.PtrToStructure<Guid>(pScheme);
                Guid subGroup = SubProcessorGuid;
                Guid setting = settingGuid;
                if (PowerReadACValueIndex(IntPtr.Zero, ref scheme, ref subGroup, ref setting, out uint value) == 0)
                    return value;
            }
            catch { }
            finally
            {
                if (pScheme != IntPtr.Zero) LocalFree(pScheme);
            }
            return null;
        }

        public static bool IsPowerPlanOptimized(HardwareSpecs? hardware = null)
        {
            uint? max = ReadActivePowerSettingAc(ProcThrottleMaxGuid);
            uint? epp = ReadActivePowerSettingAc(PerfEppGuid);
            uint? boost = ReadActivePowerSettingAc(PerfBoostModeGuid);

            if (max != 100) return false;
            if (epp.HasValue && epp.Value <= 30) return true;
            return boost == 2;
        }
        #endregion

        #region Mouse & Keyboard System Parameters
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

                    // Thông báo trực tiếp Win32 để có hiệu lực ngay lập tức mà không cần đăng xuất
                    SystemParametersInfo(SPI_SETMOUSE, 0, new[] { 0, 0, 0 }, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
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

                    SystemParametersInfo(SPI_SETMOUSE, 0, new[] { 6, 10, 1 }, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                    SystemParametersInfo(SPI_SETKEYBOARDDELAY, 1, IntPtr.Zero, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                    SystemParametersInfo(SPI_SETKEYBOARDSPEED, 31, IntPtr.Zero, SPIF_UPDATEINIFILE_AND_SENDCHANGE);
                }
                return true;
            }
            catch
            {
                return false;
            }
        }
        #endregion

        #region Native High-Speed MSI Mode Engine
        public static bool ApplyMsiModeNative(bool enable)
        {
            try
            {
                using var pciBase = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Default);
                using var pciKey = pciBase.OpenSubKey(@"SYSTEM\CurrentControlSet\Enum\PCI", true);
                if (pciKey == null) return false;

                foreach (var devName in pciKey.GetSubKeyNames())
                {
                    try
                    {
                        using var devKey = pciKey.OpenSubKey(devName, true);
                        if (devKey == null) continue;

                        foreach (var instName in devKey.GetSubKeyNames())
                        {
                            try
                            {
                                using var instKey = devKey.OpenSubKey(instName, true);
                                if (instKey == null) continue;

                                string devClass = instKey.GetValue("Class")?.ToString() ?? "";
                                bool isDisplay = devClass.Equals("Display", StringComparison.OrdinalIgnoreCase);
                                bool isNet = devClass.Equals("Net", StringComparison.OrdinalIgnoreCase);

                                if (!isDisplay && !isNet) continue;

                                using var devParams = instKey.CreateSubKey("Device Parameters", true);
                                using var intMgmt = devParams?.CreateSubKey("Interrupt Management", true);
                                if (intMgmt == null) continue;

                                if (enable)
                                {
                                    using var msiKey = intMgmt.CreateSubKey("MessageSignaledInterruptProperties", true);
                                    msiKey?.SetValue("MSISupported", 1, RegistryValueKind.DWord);

                                    // Không đặt DevicePriority = 3 (High) để tránh cướp ngắt USB chuột 1000Hz+/4000Hz+ và Audio
                                    using var affKey = intMgmt.OpenSubKey("Affinity Policy", true);
                                    affKey?.DeleteValue("DevicePriority", false);
                                }
                                else
                                {
                                    // Giữ nguyên MSISupported trên GPU để tránh crash driver; chỉ dọn DevicePriority và hoàn tác card mạng
                                    using var affKey = intMgmt.OpenSubKey("Affinity Policy", true);
                                    affKey?.DeleteValue("DevicePriority", false);

                                    if (isNet)
                                    {
                                        using var msiKey = intMgmt.OpenSubKey("MessageSignaledInterruptProperties", true);
                                        msiKey?.DeleteValue("MSISupported", false);
                                    }
                                }
                            }
                            catch { }
                        }
                    }
                    catch { }
                }
                return true;
            }
            catch
            {
                return false;
            }
        }
        #endregion

        #region Power & DNS Helpers
        public static bool EnsureHighPerformancePowerPlan(HardwareSpecs? hardware = null)
        {
            try
            {
                hardware ??= HardwareService.DetectSpecs();

                // Tối ưu trực tiếp trên scheme_current để không phá AMD PPM Driver hay EC Power Profile của Laptop OEM
                RunCli("powercfg.exe", "-setacvalueindex scheme_current sub_processor PROCTHROTTLEMAX 100");
                RunCli("powercfg.exe", "-setacvalueindex scheme_current sub_processor PROCTHROTTLEMIN 5");
                RunCli("powercfg.exe", "-setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 be337238-0d82-4146-a960-4f3749d470c7 2");

                int epp = hardware.IsLaptop ? 25 : (hardware.IsAmdProcessor ? 15 : 10);
                RunCli("powercfg.exe", $"-setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 36687f9e-e3a5-4dbf-b1dc-15eb381c6863 {epp}");
                RunCli("powercfg.exe", "-setactive scheme_current");
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static bool RestoreBalancedPowerPlan()
        {
            try
            {
                RunCli("powercfg.exe", "-setacvalueindex scheme_current 54533251-82be-4824-96c1-47b60b740d00 36687f9e-e3a5-4dbf-b1dc-15eb381c6863 50");
                RunCli("powercfg.exe", "-setactive scheme_current");
                return true;
            }
            catch
            {
                return false;
            }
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

                    var dnsList = ni.GetIPProperties().DnsAddresses;
                    if (dnsList.Any(ip => ip.ToString() == "1.1.1.1"))
                        return true;
                }
            }
            catch { }
            return false;
        }

        public static bool SetCloudflareDns(bool enableDoH = true)
        {
            try
            {
                string psDns = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' } | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ServerAddresses @('1.1.1.1', '1.0.0.1') -ErrorAction SilentlyContinue }";
                RunCli("powershell.exe", $"-NoProfile -NonInteractive -Command \"{psDns}\"", 10000);

                if (enableDoH && Environment.OSVersion.Version.Build >= 22000)
                {
                    RunCli("netsh.exe", "dns add encryption server=1.1.1.1 dohtemplate=https://cloudflare-dns.com/dns-query autoupgrade=yes udpfallback=yes", 5000);
                    RunCli("netsh.exe", "dns add encryption server=1.0.0.1 dohtemplate=https://cloudflare-dns.com/dns-query autoupgrade=yes udpfallback=yes", 5000);
                }
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static bool ResetDnsToDefault()
        {
            try
            {
                string psReset = "Get-NetAdapter -Physical -ErrorAction SilentlyContinue | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.InterfaceIndex -ResetServerAddresses -ErrorAction SilentlyContinue }";
                RunCli("powershell.exe", $"-NoProfile -NonInteractive -Command \"{psReset}\"", 10000);
                return true;
            }
            catch
            {
                return false;
            }
        }
        #endregion

        #region Registry Helpers
        public static bool SetDword(RegistryHive hive, string subKey, string valueName, int value)
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                using var key = baseKey.CreateSubKey(subKey, true);
                key?.SetValue(valueName, value, RegistryValueKind.DWord);
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static bool SetString(RegistryHive hive, string subKey, string valueName, string value)
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                using var key = baseKey.CreateSubKey(subKey, true);
                key?.SetValue(valueName, value, RegistryValueKind.String);
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static bool DeleteValue(RegistryHive hive, string subKey, string valueName)
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                using var key = baseKey.OpenSubKey(subKey, true);
                if (key != null && key.GetValue(valueName) != null)
                {
                    key.DeleteValue(valueName, false);
                }
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static bool DeleteKey(RegistryHive hive, string subKey)
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                baseKey.DeleteSubKeyTree(subKey, false);
                return true;
            }
            catch
            {
                return false;
            }
        }

        public static int GetDword(RegistryHive hive, string subKey, string valueName, int defaultValue = -1)
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                using var key = baseKey.OpenSubKey(subKey, false);
                if (key == null) return defaultValue;
                var val = key.GetValue(valueName);
                if (val is int intVal) return intVal;
                if (val is long longVal) return (int)longVal;
                if (int.TryParse(val?.ToString(), out int parsed)) return parsed;
                return defaultValue;
            }
            catch
            {
                return defaultValue;
            }
        }

        public static string GetString(RegistryHive hive, string subKey, string valueName, string defaultValue = "")
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                using var key = baseKey.OpenSubKey(subKey, false);
                return key?.GetValue(valueName)?.ToString() ?? defaultValue;
            }
            catch
            {
                return defaultValue;
            }
        }

        public static bool KeyExists(RegistryHive hive, string subKey)
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                using var key = baseKey.OpenSubKey(subKey, false);
                return key != null;
            }
            catch
            {
                return false;
            }
        }

        public static bool ValueExists(RegistryHive hive, string subKey, string valueName)
        {
            try
            {
                using var baseKey = RegistryKey.OpenBaseKey(hive, RegistryView.Default);
                using var key = baseKey.OpenSubKey(subKey, false);
                return key?.GetValue(valueName) != null;
            }
            catch
            {
                return false;
            }
        }
        #endregion

        #region Service & Command Helpers
        public static bool RunCli(string fileName, string arguments, int timeoutMs = 25000)
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = fileName,
                    Arguments = arguments,
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = false,
                    RedirectStandardError = false
                };

                using var proc = Process.Start(psi);
                if (proc == null) return false;
                if (!proc.WaitForExit(timeoutMs))
                {
                    try { proc.Kill(true); } catch { }
                    return false;
                }
                return proc.ExitCode == 0;
            }
            catch
            {
                return false;
            }
        }

        public static void SetServiceStartup(string serviceName, string startupType)
        {
            // Bảo vệ tuyệt đối Riot Vanguard (vgc, vgk)
            if (serviceName.Equals("vgc", StringComparison.OrdinalIgnoreCase) ||
                serviceName.Equals("vgk", StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            if (serviceName.StartsWith("BcastDVRUserService", StringComparison.OrdinalIgnoreCase))
            {
                int startVal = startupType.Equals("disabled", StringComparison.OrdinalIgnoreCase) ? 4 : 3;
                SetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Services\BcastDVRUserService", "Start", startVal);
                return;
            }

            RunCli("sc.exe", $"config {serviceName} start= {startupType}");
        }

        public static void StopService(string serviceName)
        {
            if (serviceName.Equals("vgc", StringComparison.OrdinalIgnoreCase) ||
                serviceName.Equals("vgk", StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            RunCli("sc.exe", $"stop {serviceName}");
        }

        public static void StartService(string serviceName)
        {
            RunCli("sc.exe", $"start {serviceName}");
        }

        public static void SetScheduledTaskState(string taskPath, bool enable)
        {
            string flag = enable ? "/Enable" : "/Disable";
            RunCli("schtasks.exe", $"/Change /TN \"{taskPath}\" {flag}");
        }
        #endregion
    }
}
