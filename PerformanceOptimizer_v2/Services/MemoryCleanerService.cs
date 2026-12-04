using System.Diagnostics;
using System.Runtime.InteropServices;

namespace PerformanceOptimizer.Services
{
    public static class MemoryCleanerService
    {
        [DllImport("ntdll.dll")]
        private static extern int NtSetSystemInformation(int SystemInformationClass, ref int SystemInformation, int SystemInformationLength);

        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool OpenProcessToken(IntPtr ProcessHandle, uint DesiredAccess, out IntPtr TokenHandle);

        [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Auto)]
        private static extern bool LookupPrivilegeValue(string? lpSystemName, string lpName, out long lpLuid);

        [StructLayout(LayoutKind.Sequential, Pack = 1)]
        private struct TOKEN_PRIVILEGES
        {
            public int PrivilegeCount;
            public long Luid;
            public int Attributes;
        }

        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool AdjustTokenPrivileges(IntPtr TokenHandle, bool DisableAllPrivileges, ref TOKEN_PRIVILEGES NewState, int BufferLength, IntPtr PreviousState, IntPtr ReturnLength);

        private const int SE_PRIVILEGE_ENABLED = 0x00000002;
        private const int TOKEN_ADJUST_PRIVILEGES = 0x0020;
        private const int TOKEN_QUERY = 0x0008;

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

        public sealed class MemoryPurgeResult
        {
            public ulong AvailableBeforeMb { get; init; }
            public ulong AvailableAfterMb { get; init; }
            public ulong TotalMemoryMb { get; init; }
            public long FreedMb { get; init; }
            public bool Success { get; init; }
        }

        public static (ulong AvailableMb, ulong TotalMb) GetMemorySnapshotMb()
        {
            try
            {
                var mem = new MEMORYSTATUSEX { dwLength = (uint)Marshal.SizeOf<MEMORYSTATUSEX>() };
                if (GlobalMemoryStatusEx(ref mem))
                {
                    return (mem.ullAvailPhys / (1024 * 1024), mem.ullTotalPhys / (1024 * 1024));
                }
            }
            catch { }
            return (0, 0);
        }

        public static bool CleanStandbyMemory()
        {
            IntPtr token = IntPtr.Zero;
            try
            {
                using var currentProcess = Process.GetCurrentProcess();
                if (OpenProcessToken(currentProcess.Handle, TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, out token))
                {
                    var tp = new TOKEN_PRIVILEGES
                    {
                        PrivilegeCount = 1,
                        Attributes = SE_PRIVILEGE_ENABLED
                    };
                    if (LookupPrivilegeValue(null, "SeProfileSingleProcessPrivilege", out tp.Luid))
                    {
                        AdjustTokenPrivileges(token, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
                    }
                }

                // Mã 80 (SystemMemoryListInformation) + 4 (MemoryPurgeStandbyList).
                // Tuyệt đối không dùng mã 3 (MemoryEmptyWorkingSets) để bảo toàn bộ nhớ Riot Vanguard (vgc.exe).
                int command = 4;
                int result = NtSetSystemInformation(80, ref command, sizeof(int));
                return result == 0;
            }
            catch
            {
                return false;
            }
            finally
            {
                if (token != IntPtr.Zero)
                {
                    CloseHandle(token);
                }
            }
        }

        public static MemoryPurgeResult PurgeRamDetailed()
        {
            var (beforeMb, totalMb) = GetMemorySnapshotMb();
            bool ok = CleanStandbyMemory();

            GC.Collect();
            GC.WaitForPendingFinalizers();
            Thread.Sleep(120);

            var (afterMb, _) = GetMemorySnapshotMb();
            return new MemoryPurgeResult
            {
                AvailableBeforeMb = beforeMb,
                AvailableAfterMb = afterMb,
                TotalMemoryMb = totalMb,
                FreedMb = (long)afterMb - (long)beforeMb,
                Success = ok
            };
        }
    }
}
