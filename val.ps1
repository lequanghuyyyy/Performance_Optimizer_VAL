# VALORANT Performance Optimizer - One-Line Bootstrapper (Pure ASCII)
# Usage: irm "https://raw.githubusercontent.com/lequanghuyyyy/Performance_Optimizer_VAL/main/val.ps1" | iex

$ErrorActionPreference = 'Stop'

$RepoRawBase = 'https://raw.githubusercontent.com/lequanghuyyyy/Performance_Optimizer_VAL/main'
$SelfUrl     = "$RepoRawBase/val.ps1"
$AppUrl      = "$RepoRawBase/ValorantOptimizer.ps1"

$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$isSta   = ([Threading.Thread]::CurrentThread.ApartmentState -eq 'STA')
$isWinPs = ($PSVersionTable.PSEdition -eq 'Desktop')

$localScript = $PSCommandPath
$localApp    = if ($localScript) { Join-Path (Split-Path -Parent $localScript) 'ValorantOptimizer.ps1' } else { $null }

if (-not $isAdmin -or -not $isSta -or -not $isWinPs) {
    Write-Host '[VALORANT Optimizer] Dang khoi chay voi quyen Administrator (Windows PowerShell STA)...' -ForegroundColor Cyan
    $argList = if ($localScript -and (Test-Path -LiteralPath $localScript)) {
        @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$localScript`"")
    } else {
        @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-Command', "`"[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; irm '$SelfUrl' | iex`"")
    }

    $startParams = @{
        FilePath     = 'powershell.exe'
        ArgumentList = $argList
    }
    if (-not $isAdmin) {
        $startParams['Verb'] = 'RunAs'
    }

    try {
        Start-Process @startParams | Out-Null
    } catch {
        Write-Host '[LOI] Can quyen Administrator de chay VALORANT Performance Optimizer.' -ForegroundColor Red
    }
    return
}

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    if ($localApp -and (Test-Path -LiteralPath $localApp)) {
        Write-Host '[VALORANT Optimizer] Dang nap ung dung tu thu muc local...' -ForegroundColor Gray
        $appCode = [System.IO.File]::ReadAllText($localApp, [System.Text.Encoding]::UTF8)
    } else {
        Write-Host '[VALORANT Optimizer] Dang tai phien ban moi nhat tu GitHub...' -ForegroundColor Gray
        $wc = New-Object System.Net.WebClient
        $wc.Encoding = [System.Text.Encoding]::UTF8
        $wc.Headers.Add('Cache-Control', 'no-cache')
        $wc.Headers.Add('User-Agent', 'ValorantPerformanceOptimizer/3.0')
        try {
            $appCode = $wc.DownloadString($AppUrl)
        } finally {
            $wc.Dispose()
        }
    }

    # Remove UTF-8 BOM if present before compiling ScriptBlock
    if ($appCode.Length -gt 0 -and [int]$appCode[0] -eq 0xFEFF) {
        $appCode = $appCode.Substring(1)
    }

    Write-Host '[VALORANT Optimizer] Dang mo giao dien...' -ForegroundColor Green
    $sb = [ScriptBlock]::Create($appCode)
    & $sb
} catch {
    Write-Host "[LOI] Khong the khoi chay VALORANT Optimizer: $($_.Exception.Message)" -ForegroundColor Red
}
