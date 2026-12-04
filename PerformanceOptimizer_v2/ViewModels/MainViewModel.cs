using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Security.Principal;
using System.Windows;
using System.Windows.Data;
using System.Windows.Media;
using Microsoft.Win32;
using PerformanceOptimizer.Models;
using PerformanceOptimizer.Services;

namespace PerformanceOptimizer.ViewModels
{
    public sealed class CategoryNavItem : INotifyPropertyChanged
    {
        private bool _isActive;
        private int _appliedCount;
        private int _totalCount;

        public string Key { get; init; } = string.Empty;
        public string Label { get; init; } = string.Empty;
        public Geometry IconGeometry { get; init; } = Geometry.Empty;

        public bool IsActive
        {
            get => _isActive;
            set
            {
                if (_isActive != value)
                {
                    _isActive = value;
                    OnPropertyChanged();
                }
            }
        }

        public int AppliedCount
        {
            get => _appliedCount;
            set
            {
                if (_appliedCount != value)
                {
                    _appliedCount = value;
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(CountLabel));
                }
            }
        }

        public int TotalCount
        {
            get => _totalCount;
            set
            {
                if (_totalCount != value)
                {
                    _totalCount = value;
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(CountLabel));
                }
            }
        }

        public string CountLabel => $"{_appliedCount}/{_totalCount}";

        public event PropertyChangedEventHandler? PropertyChanged;
        private void OnPropertyChanged([CallerMemberName] string? name = null) =>
            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
    }

    public class MainViewModel : INotifyPropertyChanged
    {
        private readonly ObservableCollection<OptimizationItem> _items;
        private readonly ICollectionView _filteredItems;
        private string _selectedCategory = OptimizationCategories.All;
        private string _searchText = string.Empty;
        private double _progressValue;
        private string _progressText = "Sẵn sàng";
        private string _currentStepText = "Chọn các mục cần thiết rồi nhấn \"Áp dụng tối ưu\" hoặc bật Chế độ thi đấu Valorant.";
        private bool _isRunning;
        private bool _isSpecsPopupOpen;
        private bool _isFpsBoostActive;
        private bool _isVanguardSafeMode = true;
        private HardwareSpecs _hardware;
        private string _ramSummaryText = "Đang đo RAM...";
        private int _gridColumns = 2;

        public MainViewModel()
        {
            IsAdmin = CheckAdmin();
            _hardware = HardwareService.DetectSpecs();
            UpdateRamSummaryFromSpecs();

            var data = OptimizationDataService.GetItems(_hardware);
            _items = new ObservableCollection<OptimizationItem>(data);

            foreach (var item in _items)
            {
                item.PropertyChanged += (_, e) =>
                {
                    if (e.PropertyName is nameof(OptimizationItem.IsSelected)
                        or nameof(OptimizationItem.Status)
                        or nameof(OptimizationItem.IsApplied))
                    {
                        RefreshSummaryProperties();
                    }
                };
            }

            // Mặc định giữ Vanguard Safe Mode bật: bỏ chọn tắt HVCI trên Win 11
            EnforceVanguardSelectionRule();

            CategoryNavItems = new ObservableCollection<CategoryNavItem>
            {
                new()
                {
                    Key = OptimizationCategories.All,
                    Label = "Tất cả mục",
                    IconGeometry = Geometry.Parse("M3,3 H10 V10 H3 Z M14,3 H21 V10 H14 Z M3,14 H10 V21 H3 Z M14,14 H21 V21 H14 Z"),
                    IsActive = true
                },
                new()
                {
                    Key = OptimizationCategories.CpuAndPower,
                    Label = "CPU & Nguồn",
                    IconGeometry = Geometry.Parse("M9,3 V5 M15,3 V5 M9,19 V21 M15,19 V21 M3,9 H5 M3,15 H5 M19,9 H21 M19,15 H21 M6,6 H18 V18 H6 Z M10,10 H14 V14 H10 Z")
                },
                new()
                {
                    Key = OptimizationCategories.GpuAndInput,
                    Label = "Đồ họa & Chuột",
                    IconGeometry = Geometry.Parse("M3,5 H21 V16 H3 Z M8,20 H16 M12,16 V20")
                },
                new()
                {
                    Key = OptimizationCategories.Network,
                    Label = "Mạng & Độ trễ",
                    IconGeometry = Geometry.Parse("M4,18 V14 M9,18 V10 M14,18 V7 M19,18 V4")
                },
                new()
                {
                    Key = OptimizationCategories.SystemAndWindows,
                    Label = "Hệ thống & Windows",
                    IconGeometry = Geometry.Parse("M12,3 L19,6 V12 C19,16.5 15.9,19.8 12,21 C8.1,19.8 5,16.5 5,12 V6 Z")
                }
            };

            _filteredItems = CollectionViewSource.GetDefaultView(_items);
            _filteredItems.Filter = FilterItem;

            RefreshCategoryCounters();
            RefreshSummaryProperties();
        }

        public ObservableCollection<OptimizationItem> Items => _items;
        public ICollectionView FilteredItems => _filteredItems;
        public ObservableCollection<CategoryNavItem> CategoryNavItems { get; }
        public HardwareSpecs Hardware => _hardware;
        public bool IsAdmin { get; }

        public string SelectedCategory
        {
            get => _selectedCategory;
            set
            {
                if (_selectedCategory != value)
                {
                    _selectedCategory = value;
                    foreach (var nav in CategoryNavItems)
                    {
                        nav.IsActive = nav.Key.Equals(value, StringComparison.OrdinalIgnoreCase);
                    }
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(CurrentSectionTitle));
                    _filteredItems.Refresh();
                    OnPropertyChanged(nameof(HasNoResults));
                }
            }
        }

        public string CurrentSectionTitle =>
            _selectedCategory == OptimizationCategories.All ? "Tất cả mục tối ưu Valorant" : _selectedCategory;

        public string SearchText
        {
            get => _searchText;
            set
            {
                if (_searchText != value)
                {
                    _searchText = value ?? string.Empty;
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(HasSearchText));
                    _filteredItems.Refresh();
                    OnPropertyChanged(nameof(HasNoResults));
                }
            }
        }

        public bool HasSearchText => !string.IsNullOrWhiteSpace(_searchText);
        public bool HasNoResults => _filteredItems.IsEmpty;

        public string RamSummaryText
        {
            get => _ramSummaryText;
            set
            {
                if (_ramSummaryText != value)
                {
                    _ramSummaryText = value;
                    OnPropertyChanged();
                }
            }
        }

        public double ProgressValue
        {
            get => _progressValue;
            set
            {
                if (Math.Abs(_progressValue - value) > 0.01)
                {
                    _progressValue = value;
                    OnPropertyChanged();
                }
            }
        }

        public string ProgressText
        {
            get => _progressText;
            set
            {
                if (_progressText != value)
                {
                    _progressText = value;
                    OnPropertyChanged();
                }
            }
        }

        public string CurrentStepText
        {
            get => _currentStepText;
            set
            {
                if (_currentStepText != value)
                {
                    _currentStepText = value;
                    OnPropertyChanged();
                }
            }
        }

        public bool IsRunning
        {
            get => _isRunning;
            set
            {
                if (_isRunning != value)
                {
                    _isRunning = value;
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(IsNotRunning));
                    OnPropertyChanged(nameof(ApplyButtonText));
                    OnPropertyChanged(nameof(RevertButtonText));
                }
            }
        }

        public bool IsNotRunning => !_isRunning;

        public bool IsSpecsPopupOpen
        {
            get => _isSpecsPopupOpen;
            set
            {
                if (_isSpecsPopupOpen != value)
                {
                    _isSpecsPopupOpen = value;
                    OnPropertyChanged();
                }
            }
        }

        public bool IsVanguardSafeMode
        {
            get => _isVanguardSafeMode;
            set
            {
                if (_isVanguardSafeMode != value)
                {
                    _isVanguardSafeMode = value;
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(VanguardSafeStatusText));
                    OnPropertyChanged(nameof(VanguardSafeSubText));
                    OnPropertyChanged(nameof(VanguardAccentBrush));
                    OnPropertyChanged(nameof(VanguardPillBgBrush));
                    OnPropertyChanged(nameof(VanguardPillBorderBrush));
                    OnPropertyChanged(nameof(FpsBoostSubText));
                }
            }
        }

        public string VanguardSafeStatusText => _isVanguardSafeMode ? "Đang bật" : "Đã tắt (Cẩn thận)";
        public string VanguardSafeSubText => _isVanguardSafeMode
            ? "Giữ nguyên HVCI để tránh lỗi VAN9005 / VAN1067"
            : "Cho phép tắt HVCI (cần kiểm tra Vanguard trên Win 11)";
        public string VanguardAccentBrush => _isVanguardSafeMode ? "#34C77B" : "#F59E0B";
        public string VanguardPillBgBrush => _isVanguardSafeMode ? "#14261E" : "#281F12";
        public string VanguardPillBorderBrush => _isVanguardSafeMode ? "#1F4A36" : "#5C4318";

        public bool IsFpsBoostActive
        {
            get => _isFpsBoostActive;
            set
            {
                if (_isFpsBoostActive != value)
                {
                    _isFpsBoostActive = value;
                    OnPropertyChanged();
                    OnPropertyChanged(nameof(FpsBoostStatusText));
                    OnPropertyChanged(nameof(FpsBoostSubText));
                    OnPropertyChanged(nameof(FpsBoostTrackBrush));
                    OnPropertyChanged(nameof(FpsBoostAccentBrush));
                    OnPropertyChanged(nameof(FpsBoostKnobAlignment));
                }
            }
        }

        public string FpsBoostStatusText => _isFpsBoostActive ? "Đang bật" : "Đang tắt";
        public string FpsBoostSubText => _isFpsBoostActive
            ? (_isVanguardSafeMode
                ? "Turbo Boost + ưu tiên GPU/UDP Valorant (giữ HVCI an toàn)"
                : "Turbo Boost + tắt HVCI + ưu tiên GPU/UDP tối đa")
            : "Chế độ cân bằng để làm việc mát máy";
        public string FpsBoostTrackBrush => _isFpsBoostActive ? "#C8323F" : "#2B313C";
        public string FpsBoostAccentBrush => _isFpsBoostActive ? "#F3F4F6" : "#8A93A2";
        public HorizontalAlignment FpsBoostKnobAlignment =>
            _isFpsBoostActive ? HorizontalAlignment.Right : HorizontalAlignment.Left;

        public int SelectedCount => _items.Count(x => x.IsSelected);
        public int AppliedCount => _items.Count(x => x.IsApplied);
        public int ReversibleSelectedCount => _items.Count(x => x.IsSelected && x.IsReversible);
        public int TotalCount => _items.Count;

        public string ApplyButtonText => IsRunning
            ? "Đang áp dụng..."
            : $"Áp dụng tối ưu ({SelectedCount})";

        public string RevertButtonText => IsRunning
            ? "Đang xử lý..."
            : $"Hoàn tác đã chọn ({ReversibleSelectedCount})";

        public int GridColumns
        {
            get => _gridColumns;
            set
            {
                if (_gridColumns != value)
                {
                    _gridColumns = value;
                    OnPropertyChanged();
                }
            }
        }

        public void UpdateLayoutForWidth(double width)
        {
            GridColumns = width >= 980 ? 2 : 1;
        }

        public void FilterByCategory(string category)
        {
            SelectedCategory = category;
        }

        public void ClearSearch()
        {
            SearchText = string.Empty;
        }

        public void ToggleVanguardSafeMode()
        {
            if (IsRunning) return;
            IsVanguardSafeMode = !IsVanguardSafeMode;
            EnforceVanguardSelectionRule();

            var hvci = FindItem(TweakId.CoreIsolationHvci);
            if (hvci != null && !hvci.IsApplied)
            {
                hvci.SyncScannedState(false, _isVanguardSafeMode);
            }
        }

        public void SelectRecommendedValorant()
        {
            if (IsRunning) return;
            foreach (var item in _items)
            {
                if (_isVanguardSafeMode && item.IsVanguardSensitive)
                {
                    item.IsSelected = false;
                }
                else
                {
                    item.IsSelected = item.IsRecommendedForValorant;
                }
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
                if (_isVanguardSafeMode && item.IsVanguardSensitive)
                {
                    item.IsSelected = false;
                    continue;
                }
                item.IsSelected = true;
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

        public async Task OpenSpecsPopupAsync()
        {
            IsSpecsPopupOpen = true;
            var latest = await Task.Run(HardwareService.DetectSpecs);
            _hardware = latest;
            UpdateRamSummaryFromSpecs();
            OnPropertyChanged(nameof(Hardware));
        }

        public void CloseSpecsPopup()
        {
            IsSpecsPopupOpen = false;
        }

        public async Task ScanSystemStateAsync()
        {
            if (IsRunning) return;
            ProgressText = "Đang kiểm tra trạng thái Windows...";

            var snapshot = _items.ToList();
            var result = await Task.Run(() =>
            {
                var states = new Dictionary<TweakId, bool>(snapshot.Count);
                foreach (var item in snapshot)
                {
                    bool applied = false;
                    if (item.CheckStatus != null)
                    {
                        try { applied = item.CheckStatus(); } catch { }
                    }
                    states[item.Id] = applied;
                }

                int quantum = NativeTweakService.GetDword(RegistryHive.LocalMachine, @"SYSTEM\CurrentControlSet\Control\PriorityControl", "Win32PrioritySeparation", 2);
                bool powerOk = NativeTweakService.IsPowerPlanOptimized(_hardware);
                var mem = MemoryCleanerService.GetMemorySnapshotMb();
                return (states, quantum == 38 && powerOk, mem);
            });

            foreach (var item in _items)
            {
                if (result.states.TryGetValue(item.Id, out bool applied))
                {
                    item.SyncScannedState(applied, _isVanguardSafeMode && item.IsVanguardSensitive);
                }
            }

            IsFpsBoostActive = result.Item2;
            UpdateRamSummary(result.mem.AvailableMb, result.mem.TotalMb);
            RefreshCategoryCounters();
            RefreshSummaryProperties();
            ProgressText = $"Đã quét xong • {AppliedCount}/{TotalCount} mục đang bật tối ưu";
        }

        public async Task ApplySelectedAsync()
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
            int total = selected.Count;
            int processed = 0;
            int succeeded = 0;
            int failed = 0;
            int protectedSkipped = 0;
            bool requiresRestart = false;

            CurrentStepText = $"Đang áp dụng {total} mục đã chọn...";

            foreach (var item in selected)
            {
                if (_isVanguardSafeMode && item.IsVanguardSensitive)
                {
                    item.Status = OptimizationStatus.Protected;
                    protectedSkipped++;
                    processed++;
                    ProgressValue = Math.Round((double)processed / total * 100, 0);
                    ProgressText = $"Tiến độ: {processed}/{total} mục";
                    continue;
                }

                item.Status = OptimizationStatus.Running;
                CurrentStepText = $"[{processed + 1}/{total}] {item.Title}";

                bool ok = false;
                if (item.NativeApply != null)
                {
                    try { ok = await Task.Run(() => item.NativeApply()); }
                    catch { ok = false; }
                }

                item.Status = ok ? OptimizationStatus.Success : OptimizationStatus.Failed;
                if (ok)
                {
                    succeeded++;
                    if (item.RequiresRestart) requiresRestart = true;
                }
                else
                {
                    failed++;
                }

                processed++;
                ProgressValue = Math.Round((double)processed / total * 100, 0);
                ProgressText = $"Tiến độ: {processed}/{total} mục ({ProgressValue:0}%)";
            }

            var memAfter = await Task.Run(() =>
            {
                MemoryCleanerService.CleanStandbyMemory();
                return MemoryCleanerService.GetMemorySnapshotMb();
            });
            UpdateRamSummary(memAfter.AvailableMb, memAfter.TotalMb);

            RefreshCategoryCounters();
            RefreshSummaryProperties();

            string restartHint = requiresRestart ? " Khởi động lại máy để toàn bộ thay đổi có hiệu lực." : "";
            string failHint = failed > 0 ? $" ({failed} mục không áp dụng được trên máy này)" : "";
            string protectHint = protectedSkipped > 0 ? $" • Bỏ qua {protectedSkipped} mục bảo vệ Vanguard" : "";

            CurrentStepText = $"Hoàn tất: áp dụng thành công {succeeded}/{total} mục{failHint}{protectHint}.{restartHint}";
            ProgressText = $"Đã tối ưu {AppliedCount}/{TotalCount} mục trên hệ thống";
            IsRunning = false;
        }

        public async Task RevertSelectedAsync()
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
            int processed = 0;
            int reverted = 0;

            CurrentStepText = $"Đang hoàn tác {total} mục về mặc định Windows...";

            foreach (var item in selected)
            {
                item.Status = OptimizationStatus.Running;
                CurrentStepText = $"[Hoàn tác {processed + 1}/{total}] {item.Title}";

                bool ok = false;
                if (item.NativeRevert != null)
                {
                    try { ok = await Task.Run(() => item.NativeRevert()); }
                    catch { ok = false; }
                }

                item.Status = ok ? OptimizationStatus.Reverted : OptimizationStatus.Failed;
                if (ok) reverted++;

                processed++;
                ProgressValue = Math.Round((double)processed / total * 100, 0);
                ProgressText = $"Hoàn tác: {processed}/{total} mục ({ProgressValue:0}%)";
            }

            RefreshCategoryCounters();
            RefreshSummaryProperties();
            CurrentStepText = $"Đã hoàn tác {reverted}/{total} mục về mặc định Windows.";
            ProgressText = $"Còn {AppliedCount}/{TotalCount} mục đang bật tối ưu";
            IsRunning = false;
        }

        public async Task RevertSingleItemAsync(OptimizationItem item)
        {
            if (item == null || !item.IsReversible || IsRunning) return;

            IsRunning = true;
            item.Status = OptimizationStatus.Running;
            CurrentStepText = $"Đang hoàn tác: {item.Title}";

            bool ok = false;
            if (item.NativeRevert != null)
            {
                try { ok = await Task.Run(() => item.NativeRevert()); }
                catch { ok = false; }
            }

            item.Status = ok ? OptimizationStatus.Reverted : OptimizationStatus.Failed;
            RefreshCategoryCounters();
            RefreshSummaryProperties();
            CurrentStepText = ok
                ? $"Đã hoàn tác \"{item.Title}\" về mặc định Windows."
                : $"Không thể hoàn tác \"{item.Title}\". Hãy kiểm tra quyền Administrator.";
            IsRunning = false;
        }

        public async Task ToggleFpsBoostAsync()
        {
            if (IsRunning) return;
            IsRunning = true;

            bool willEnable = !IsFpsBoostActive;
            ProgressValue = 25;

            if (willEnable)
            {
                CurrentStepText = "Đang bật chế độ thi đấu VALORANT...";
                ProgressText = _isVanguardSafeMode
                    ? "Turbo Boost, CPU Quantum 38, MMCSS High, tắt GameDVR & giữ HVCI cho Vanguard"
                    : "Turbo Boost, CPU Quantum 38, MMCSS High, tắt GameDVR & tắt HVCI";

                var coreIds = new[]
                {
                    TweakId.PowerPlanTurbo,
                    TweakId.CpuQuantum,
                    TweakId.CpuPowerThrottling,
                    TweakId.GraphicsHagsAndGameDvr,
                    TweakId.ValorantDedicatedGpu,
                    TweakId.MmcssGamingPriority,
                    TweakId.NetworkUdpGamingStack
                };

                var results = await Task.Run(() =>
                {
                    var appliedMap = new Dictionary<TweakId, bool>();

                    var hvci = FindItem(TweakId.CoreIsolationHvci);
                    if (hvci != null)
                    {
                        if (_isVanguardSafeMode)
                        {
                            hvci.NativeRevert?.Invoke();
                            appliedMap[TweakId.CoreIsolationHvci] = false;
                        }
                        else
                        {
                            appliedMap[TweakId.CoreIsolationHvci] = hvci.NativeApply?.Invoke() ?? false;
                        }
                    }

                    foreach (var id in coreIds)
                    {
                        var it = FindItem(id);
                        if (it?.NativeApply != null)
                        {
                            appliedMap[id] = it.NativeApply();
                        }
                    }

                    NativeTweakService.StopService("BcastDVRUserService");
                    MemoryCleanerService.CleanStandbyMemory();
                    var mem = MemoryCleanerService.GetMemorySnapshotMb();
                    return (appliedMap, mem);
                });

                foreach (var kv in results.appliedMap)
                {
                    var it = FindItem(kv.Key);
                    if (it == null) continue;
                    if (kv.Key == TweakId.CoreIsolationHvci && _isVanguardSafeMode)
                    {
                        it.Status = OptimizationStatus.Protected;
                    }
                    else
                    {
                        it.Status = kv.Value ? OptimizationStatus.Success : OptimizationStatus.Failed;
                    }
                }

                UpdateRamSummary(results.mem.AvailableMb, results.mem.TotalMb);
                IsFpsBoostActive = true;
                ProgressValue = 100;
                CurrentStepText = _isVanguardSafeMode
                    ? "Đã bật chế độ thi đấu VALORANT (An toàn Vanguard). Sẵn sàng vào trận."
                    : "Đã bật chế độ thi đấu VALORANT tối đa (đã tắt HVCI — cần khởi động lại máy).";
                ProgressText = $"Đang tối ưu {AppliedCount}/{TotalCount} mục";
            }
            else
            {
                CurrentStepText = "Đang đưa máy về chế độ cân bằng làm việc...";
                ProgressText = "Khôi phục gói nguồn Balanced, CPU mặc định và bật lại HVCI bảo mật";

                await Task.Run(() =>
                {
                    FindItem(TweakId.CoreIsolationHvci)?.NativeRevert?.Invoke();
                    FindItem(TweakId.PowerPlanTurbo)?.NativeRevert?.Invoke();
                    FindItem(TweakId.CpuQuantum)?.NativeRevert?.Invoke();
                    FindItem(TweakId.CpuPowerThrottling)?.NativeRevert?.Invoke();
                });

                foreach (var id in new[] { TweakId.PowerPlanTurbo, TweakId.CpuQuantum, TweakId.CpuPowerThrottling, TweakId.CoreIsolationHvci })
                {
                    var it = FindItem(id);
                    if (it != null) it.Status = OptimizationStatus.Reverted;
                }

                IsFpsBoostActive = false;
                ProgressValue = 100;
                CurrentStepText = "Đã tắt chế độ thi đấu: CPU về cân bằng mát máy, vẫn giữ các tối ưu nền khác.";
                ProgressText = $"Còn {AppliedCount}/{TotalCount} mục đang bật tối ưu";
            }

            RefreshCategoryCounters();
            RefreshSummaryProperties();
            IsRunning = false;
        }

        public async Task PurgeRamInstantlyAsync()
        {
            if (IsRunning) return;
            IsRunning = true;
            ProgressValue = 30;
            CurrentStepText = "Đang xả bộ nhớ chờ (Standby List) an toàn cho Vanguard...";
            ProgressText = "Không can thiệp Working Set của Riot Vanguard";

            var stats = await Task.Run(MemoryCleanerService.PurgeRamDetailed);
            UpdateRamSummary(stats.AvailableAfterMb, stats.TotalMemoryMb);

            ProgressValue = 100;
            CurrentStepText = stats.FreedMb > 0
                ? $"Đã giải phóng thêm {stats.FreedMb:N0} MB RAM (Khả dụng: {stats.AvailableAfterMb:N0} MB)."
                : $"RAM đang ở trạng thái gọn nhất (Khả dụng: {stats.AvailableAfterMb:N0} MB).";
            ProgressText = "Hoàn tất dọn Standby RAM";
            IsRunning = false;
        }

        public async Task CreateRestorePointAsync()
        {
            if (IsRunning) return;
            IsRunning = true;
            ProgressValue = 25;
            CurrentStepText = "Đang tạo System Restore Point trên ổ C:...";
            ProgressText = "Thao tác có thể mất 10-30 giây";

            const string script = @"
$ProgressPreference = 'SilentlyContinue'
Set-Service -Name vss -StartupType Manual -ErrorAction SilentlyContinue
Start-Service -Name vss -ErrorAction SilentlyContinue
Enable-ComputerRestore -Drive 'C:\' -ErrorAction SilentlyContinue
Checkpoint-Computer -Description 'Truoc_Khi_Toi_Uu_Valorant' -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
";

            bool ok = await PowerShellRunner.ExecuteScriptAsync(script, null, 90000);
            ProgressValue = 100;
            CurrentStepText = ok
                ? "Đã tạo điểm khôi phục 'Truoc_Khi_Toi_Uu_Valorant' trên ổ C:."
                : "Không thể tạo Restore Point (Windows chỉ cho phép tạo 1 điểm mới mỗi 24 giờ hoặc System Protection bị khóa).";
            ProgressText = ok ? "Đã lưu điểm khôi phục an toàn" : "Tạo điểm khôi phục chưa hoàn tất";
            IsRunning = false;
        }

        public async Task CleanTempAndDismAsync()
        {
            if (IsRunning) return;
            IsRunning = true;
            ProgressValue = 20;
            CurrentStepText = "Đang dọn thư mục Temp, cache Windows Update và chạy DISM Cleanup...";
            ProgressText = "Quá trình DISM có thể mất 1-2 phút, vui lòng đợi";

            const string script = @"
$ProgressPreference = 'SilentlyContinue'
Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue
Stop-Service -Name bits -Force -ErrorAction SilentlyContinue
Get-ChildItem -Path 'C:\Windows\SoftwareDistribution\Download' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Get-ChildItem -Path $env:TEMP -Exclude '.net*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Get-ChildItem -Path 'C:\Windows\Temp' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Start-Service -Name wuauserv -ErrorAction SilentlyContinue
Start-Service -Name bits -ErrorAction SilentlyContinue
& dism.exe /Online /Cleanup-Image /StartComponentCleanup /NoRestart 2>$null | Out-Null
exit 0
";

            bool ok = await PowerShellRunner.ExecuteScriptAsync(script, null, 240000);
            var latestSpecs = await Task.Run(HardwareService.DetectSpecs);
            _hardware = latestSpecs;
            OnPropertyChanged(nameof(Hardware));

            ProgressValue = 100;
            CurrentStepText = ok
                ? $"Hoàn tất dọn rác Temp & DISM Component Cleanup. {_hardware.DiskDetails}"
                : "Quá trình dọn rác gặp lỗi hoặc quá thời gian chờ.";
            ProgressText = ok ? "Đã giải phóng dung lượng ổ hệ thống" : "Dọn rác chưa hoàn tất";
            IsRunning = false;
        }

        private OptimizationItem? FindItem(TweakId id) => _items.FirstOrDefault(x => x.Id == id);

        private void EnforceVanguardSelectionRule()
        {
            if (!_isVanguardSafeMode) return;
            foreach (var item in _items.Where(x => x.IsVanguardSensitive))
            {
                item.IsSelected = false;
            }
        }

        private bool FilterItem(object obj)
        {
            if (obj is not OptimizationItem item) return false;

            bool catMatch = _selectedCategory == OptimizationCategories.All ||
                            item.Category.Equals(_selectedCategory, StringComparison.OrdinalIgnoreCase);
            if (!catMatch) return false;

            if (string.IsNullOrWhiteSpace(_searchText)) return true;

            string q = _searchText.Trim();
            return item.Title.Contains(q, StringComparison.OrdinalIgnoreCase)
                || item.Description.Contains(q, StringComparison.OrdinalIgnoreCase)
                || item.Tags.Any(t => t.Contains(q, StringComparison.OrdinalIgnoreCase));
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
            OnPropertyChanged(nameof(SelectedCount));
            OnPropertyChanged(nameof(AppliedCount));
            OnPropertyChanged(nameof(ReversibleSelectedCount));
            OnPropertyChanged(nameof(ApplyButtonText));
            OnPropertyChanged(nameof(RevertButtonText));
        }

        private void UpdateRamSummaryFromSpecs()
        {
            RamSummaryText = _hardware.RamSizeGb > 0
                ? $"Trống {_hardware.RamAvailableGb:0.#} / {_hardware.RamSizeGb:0.#} GB"
                : "Đang đo RAM...";
        }

        private void UpdateRamSummary(ulong availMb, ulong totalMb)
        {
            if (totalMb > 0)
            {
                double availGb = availMb / 1024.0;
                double totalGb = totalMb / 1024.0;
                RamSummaryText = $"Trống {availGb:0.#} / {totalGb:0.#} GB";
            }
        }

        private static bool CheckAdmin()
        {
            try
            {
                var id = WindowsIdentity.GetCurrent();
                var principal = new WindowsPrincipal(id);
                return principal.IsInRole(WindowsBuiltInRole.Administrator);
            }
            catch
            {
                return false;
            }
        }

        public event PropertyChangedEventHandler? PropertyChanged;
        protected void OnPropertyChanged([CallerMemberName] string? name = null)
        {
            PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(name));
        }
    }
}
