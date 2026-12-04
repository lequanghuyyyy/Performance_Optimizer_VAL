@echo off
setlocal EnableDelayedExpansion
chcp 65001 >nul
title VALORANT Performance Optimizer v3.0 - Build
echo ================================================================
echo    VALORANT PERFORMANCE OPTIMIZER v3.0 - BUILD PIPELINE
echo ================================================================
echo.
echo [1/3] Dang kiem tra moi truong .NET SDK...
dotnet --version >nul 2>&1
if !errorlevel! neq 0 (
    echo [LOI] Khong tim thay .NET SDK tren may tinh!
    echo Vui long cai dat .NET 10 SDK tu: https://dotnet.microsoft.com/download
    pause
    exit /b 1
)

echo [2/3] Dang dong goi Single-File Executable doc lap (Self-Contained)...
echo      - Target: Windows x64 (Win 10 / Win 11)
echo.

set "SCRIPT_DIR=%~dp0"
if exist "!SCRIPT_DIR!PerformanceOptimizer_v2\PerformanceOptimizer.csproj" (
    set "PROJECT_PATH=!SCRIPT_DIR!PerformanceOptimizer_v2\PerformanceOptimizer.csproj"
    set "OUTPUT_DIR=!SCRIPT_DIR!dist"
    set "FINAL_EXE=!SCRIPT_DIR!ValorantOptimizer.exe"
) else (
    set "PROJECT_PATH=!SCRIPT_DIR!PerformanceOptimizer.csproj"
    set "OUTPUT_DIR=!SCRIPT_DIR!..\dist"
    set "FINAL_EXE=!SCRIPT_DIR!..\ValorantOptimizer.exe"
)

dotnet publish "!PROJECT_PATH!" -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true -o "!OUTPUT_DIR!"

if !errorlevel! neq 0 (
    echo.
    echo [LOI] Qua trinh bien dich that bai!
    pause
    exit /b 1
)

echo.
echo [3/3] Xuat file EXE hoan chinh va don dep thu muc tam...
taskkill /f /im ValorantOptimizer.exe >nul 2>&1
timeout /t 1 /nobreak >nul
copy /y "!OUTPUT_DIR!\PerformanceOptimizer.exe" "!FINAL_EXE!" >nul
if !errorlevel! equ 0 (
    if exist "!OUTPUT_DIR!" rd /s /q "!OUTPUT_DIR!" >nul 2>&1
) else (
    echo [CANH BAO] Khong the ghi de file EXE do dang chay!
    echo File moi duoc luu tam tai: !OUTPUT_DIR!\PerformanceOptimizer.exe
)

echo.
echo ================================================================
echo    [THANH CONG] Da tao file EXE doc lap:
echo    !FINAL_EXE!
echo ================================================================
echo.
pause
