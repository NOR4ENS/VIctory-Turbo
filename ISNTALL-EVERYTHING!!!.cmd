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

:: Parse arguments properly using a loop
set "PS_ARGS="
:parse_args
if "%~1"=="" goto run_installer

if /i "%~1"=="/desktop" (
    set "PS_ARGS=%PS_ARGS% -DesktopShortcut"
    shift
    goto parse_args
)
if /i "%~1"=="/startmenu" (
    set "PS_ARGS=%PS_ARGS% -StartMenuShortcut"
    shift
    goto parse_args
)
if /i "%~1"=="/autowarm" (
    set "PS_ARGS=%PS_ARGS% -AutoWarm"
    shift
    goto parse_args
)
if /i "%~1"=="/noffx" (
    set "PS_ARGS=%PS_ARGS% -NoFfx"
    shift
    goto parse_args
)
if /i "%~1"=="/force" (
    set "PS_ARGS=%PS_ARGS% -Force"
    shift
    goto parse_args
)
if /i "%~1"=="/uninstall" (
    set "PS_ARGS=%PS_ARGS% -Uninstall"
    shift
    goto parse_args
)
if /i "%~1"=="/check" (
    set "PS_ARGS=%PS_ARGS% -CheckOnly"
    shift
    goto parse_args
)
if /i "%~1"=="/lowgpu" (
    set "PS_ARGS=%PS_ARGS% -DefaultGpuMode low-gpu"
    shift
    goto parse_args
)
if /i "%~1"=="/performance" (
    set "PS_ARGS=%PS_ARGS% -DefaultGpuMode performance"
    shift
    goto parse_args
)
if /i "%~1"=="/balanced" (
    set "PS_ARGS=%PS_ARGS% -DefaultGpuMode balanced"
    shift
    goto parse_args
)

:: Handle /game:path or /game=path
if /i "%~1"=="/game:*" (
    set "arg=%~1"
    set "PS_ARGS=%PS_ARGS% -GamePath %arg:/game:=%
    shift
    goto parse_args
)
if /i "%~1"=="/game=*" (
    set "arg=%~1"
    set "PS_ARGS=%PS_ARGS% -GamePath %arg:/game==%
    shift
    goto parse_args
)

:: Unknown argument - pass through (for future compatibility)
set "PS_ARGS=%PS_ARGS% %~1"
shift
goto parse_args

:run_installer
echo Running installer with arguments: %PS_ARGS%
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%INSTALL_PS1%" %PS_ARGS%

echo.
echo =========================================================================
if errorlevel 1 (
    echo Installation completed with errors (exit code %errorlevel%)
) else (
    echo Installation completed successfully
)
echo =========================================================================
pause