@echo off
:: VIctory-NVIDIA-AMD Portable - Unified Installer Wrapper
:: Runs the PowerShell installer with common options

set "SCRIPT_DIR=%~dp0scripts"
set "INSTALL_PS1=%SCRIPT_DIR%\Install-VIctory-AMD.ps1"

if not exist "%INSTALL_PS1%" (
    echo ERROR: Install-VIctory-AMD.ps1 not found in scripts folder
    echo Run this from the repository root directory
    pause
    exit /b 1
)

echo =========================================================================
echo  VIctory-NVIDIA-AMD Portable - Unified Installer
echo =========================================================================
echo.

:: Convert forward-slash args to dash for PowerShell
set "ALL_ARGS=%*"
set "ALL_ARGS=%ALL_ARGS:/desktop=-DesktopShortcut%"
set "ALL_ARGS=%ALL_ARGS:/startmenu=-StartMenuShortcut%"
set "ALL_ARGS=%ALL_ARGS:/autowarm=-AutoWarm%"
set "ALL_ARGS=%ALL_ARGS:/noffx=-NoFfx%"
set "ALL_ARGS=%ALL_ARGS:/force=-Force%"
set "ALL_ARGS=%ALL_ARGS:/uninstall=-Uninstall%"
set "ALL_ARGS=%ALL_ARGS:/check=-CheckOnly%"
set "ALL_ARGS=%ALL_ARGS:/lowgpu=-DefaultGpuMode low-gpu%"
set "ALL_ARGS=%ALL_ARGS:/performance=-DefaultGpuMode performance%"
set "ALL_ARGS=%ALL_ARGS:/balanced=-DefaultGpuMode balanced%"

:: Handle /game:path or /game=path
set "ARGS=%ALL_ARGS%"
for %%a in (%ALL_ARGS%) do (
    if /i "%%a"=="/game:" (
        set "ARGS=%ARGS:/game:=-GamePath %"
    )
    if /i "%%a"=="/game=" (
        set "ARGS=%ARGS:/game==-GamePath %"
    )
)

echo Running installer with arguments: %ARGS%
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%INSTALL_PS1%" %ARGS%

echo.
echo =========================================================================
if errorlevel 1 (
    echo Installation completed with errors (exit code %errorlevel%)
) else (
    echo Installation completed successfully
)
echo =========================================================================
pause