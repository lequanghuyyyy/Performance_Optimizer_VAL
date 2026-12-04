namespace PerformanceOptimizer.Models
{
    public class HardwareSpecs
    {
        // CPU
        public string CpuName { get; set; } = "Đang kiểm tra...";
        public string CpuDetails { get; set; } = string.Empty;
        public string CpuArchitectureNote { get; set; } = "x64";

        // Adaptive flags
        public bool IsLaptop { get; set; }
        public bool IsAmdProcessor { get; set; }
        public bool IsAmdDualCcdX3D { get; set; }
        public bool IsIntelHybrid { get; set; }
        public bool HasDedicatedGpu { get; set; }
        public bool IsWindows11 { get; set; }
        public double RamSizeGb { get; set; } = 16.0;
        public double RamAvailableGb { get; set; }

        // GPU
        public string GpuName { get; set; } = "Đang kiểm tra...";
        public string GpuDetails { get; set; } = string.Empty;

        // RAM & Disk
        public string RamTotal { get; set; } = "Đang kiểm tra...";
        public string RamDetails { get; set; } = string.Empty;
        public string DiskTotal { get; set; } = "Đang kiểm tra...";
        public string DiskDetails { get; set; } = string.Empty;

        // OS & Valorant
        public string OsVersion { get; set; } = "Windows";
        public string NetworkAdapter { get; set; } = "Chưa nhận diện";
        public string ValorantPath { get; set; } = string.Empty;
        public string ValorantStatus => string.IsNullOrEmpty(ValorantPath)
            ? "Chưa tìm thấy VALORANT trên máy"
            : $"Đã tìm thấy: {ValorantPath}";
    }
}
