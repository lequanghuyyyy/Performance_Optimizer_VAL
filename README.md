# VALORANT Performance Optimizer v3.0

Công cụ tối ưu Windows 10/11 gọn nhẹ (C# WPF Native) tập trung hoàn toàn vào **VALORANT**: giảm độ trễ input, ổn định 1% Low FPS, tối ưu mạng UDP, bảo toàn **Riot Vanguard (vgc/vgk)** và hỗ trợ hoàn tác từng mục về mặc định.

---

## Tính năng chính

- **Tập trung 100% cho VALORANT (20 mục tinh gọn):** Loại bỏ các tinh chỉnh không liên quan đến game (Dev tools, đổi giao diện Explorer, tweak giả lập).
- **Bảo vệ Riot Vanguard mặc định:** Không can thiệp dịch vụ `vgc`/`vgk`, không xóa Working Set khi dọn RAM, giữ `hypervisorlaunchtype auto` và mặc định không tắt HVCI trên Windows 11 để phòng lỗi `VAN9005` / `VAN1067`.
- **Tự thích ứng phần cứng:**
  - Phân biệt **PC Desktop / Laptop OEM** để chọn mức `PERFEPP` an toàn trên gói nguồn hiện hành.
  - Nhận diện **AMD Dual-CCD 3D V-Cache** và **Intel Hybrid (P-Core/E-Core)** để giữ đúng luồng game.
  - Tự động dò đường dẫn `VALORANT-Win64-Shipping.exe` từ `RiotClientInstalls.json` để ép GPU rời hiệu năng cao (chỉ áp dụng khi máy có GPU rời).
- **Chế độ Thi đấu VALORANT (1 chạm):** Bật nhanh toàn bộ tinh chỉnh cốt lõi khi vào game; tắt đi để đưa CPU về Balanced mát máy khi làm việc mà vẫn giữ các tối ưu nền.
- **Tác vụ bảo trì tách riêng:** Dọn Standby RAM tức thì (xem RAM trống trực tiếp), tạo System Restore Point và dọn rác Temp/DISM được tách ra thanh bên để thao tác tối ưu chính luôn hoàn tất trong vài giây.
- **Hoàn tác 2 chiều:** Hỗ trợ hoàn tác từng mục hoặc hoàn tác hàng loạt về đúng giá trị mặc định của Windows.

---

## Danh mục 20 hạng mục tối ưu

### 1. CPU & Nguồn
- **Gói nguồn & Max Turbo Boost:** Mở khóa xung tối đa 100%, Min 5% và EPP thích ứng PC/Laptop/AMD/Intel; kiểm tra trạng thái trực tiếp qua Win32 `powrprof.dll`.
- **Ưu tiên cửa sổ game (`Win32PrioritySeparation = 38`):** Ưu tiên chu kỳ CPU cho cửa sổ game foreground.
- **Điều phối nhân CPU & Power Throttling:** Tắt Power Throttling với CPU thường, giữ nguyên trên Intel Hybrid để Intel Thread Director phân đúng P-Core.
- **Bộ nhớ Kernel trên RAM & NTFS:** `DisablePagingExecutive = 1` (khi RAM >= 8GB), `LargeSystemCache = 0` và tắt cập nhật `NtfsDisableLastAccessUpdate`.
- **Tắt Core Isolation / HVCI (Tùy chọn nâng cao):** Mặc định bỏ chọn khi bật *Bảo vệ Riot Vanguard*.

### 2. Đồ họa & Chuột
- **Game Mode, HAGS & tắt GameDVR:** Bật Windows Game Mode, bật HAGS cho GPU rời và tắt quay nền Xbox/GameDVR.
- **Ép GPU rời cho VALORANT & Riot Client:** Gán `GpuPreference=2` cho đúng file thực thi Valorant phát hiện trên máy.
- **Windows MMCSS Gaming Priority:** Cấu hình hồ sơ `Tasks\Games` (`GPU Priority = 8`, `Priority = 6`, `Scheduling Category = High`).
- **MSI Mode cho GPU & Card mạng:** Giảm DPC Latency, không ép `DevicePriority = High` để tránh xung đột chuột polling rate cao (1000Hz+).
- **Chuột Raw 1:1 & phản hồi bàn phím:** Tắt gia tốc chuột, giảm Keyboard Delay, tắt StickyKeys và áp dụng ngay lập tức qua Win32 `SystemParametersInfo`.

### 3. Mạng & Độ trễ
- **Network Stack cho UDP Valorant:** Tắt `NetworkThrottlingIndex`, đặt `SystemResponsiveness = 10`, mở rộng cổng TCP và dọn cờ `TcpAckFrequency` tránh bão ngắt DPC.
- **Card mạng dây Ethernet:** Tắt Energy Efficient Ethernet (EEE) và Green Ethernet, giữ Interrupt Moderation.
- **Card mạng Wi-Fi:** Đặt Transmit Power cao nhất và Roaming Aggressiveness thấp nhất.
- **DNS Cloudflare 1.1.1.1 (tùy chọn):** Đổi DNS sang `1.1.1.1` / `1.0.0.1` kèm DoH trên Windows 11, hoàn tác về DHCP dễ dàng.

### 4. Hệ thống & Windows
- **Bảo toàn Hypervisor cho Riot Vanguard:** Đặt `bcdedit /set hypervisorlaunchtype auto`.
- **Tắt dịch vụ nền dư thừa & chặn tự reboot Update:** Vô hiệu hóa `DiagTrack`, `SysMain`, `MapsBroker`, `BcastDVRUserService`... và hoàn tác đúng chuẩn khởi động mặc định của Windows.
- **Tắt Scheduled Tasks chẩn đoán nền:** Giảm tải SSD/CPU ngầm (`DiskDiagnostic`, `ProgramDataUpdater`, `CEIP`).
- **Tắt Telemetry, Copilot, Recall & Bing Start Menu:** Giảm tiến trình nền không cần thiết.
- **Tắt hiệu ứng trong suốt Windows & trễ menu:** Giảm tải DWM khi Alt-Tab mà không làm đổi Dark/Light theme hiện có của bạn.
- **Hoãn cập nhật tính năng lớn Windows Update (365 ngày):** Vẫn nhận bản vá bảo mật, tránh lỗi driver bất ngờ.

---

## Cách build file `.exe` độc lập

Cài đặt [.NET 10 SDK](https://dotnet.microsoft.com/download) rồi chạy file:

```bat
PerformanceOptimizer_v2\build_Optimizer.bat
```

---

## Dọn Dẹp & Tối Ưu Nhanh Bằng PowerShell

> Mở **PowerShell với quyền Administrator**, bấm nút **Copy** ở góc trên bên phải khung code rồi paste chạy trực tiếp (lưu ý: `powercfg -h off` sẽ tắt chế độ Hibernate để giải phóng dung lượng ổ C).

```powershell
Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue
Stop-Service -Name bits -Force -ErrorAction SilentlyContinue
Remove-Item -Path "C:\Windows\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "C:\Windows\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
Start-Service -Name wuauserv -ErrorAction SilentlyContinue
Start-Service -Name bits -ErrorAction SilentlyContinue
Clear-RecycleBin -DriveLetter C -Force -ErrorAction SilentlyContinue
Dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase
powercfg -h off
```
