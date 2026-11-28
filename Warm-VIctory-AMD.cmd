@echo off
setlocal EnableExtensions
set "SCRIPT=%~dp0scripts\warm.ps1"
set "PS_ARGS="

:parse
if "%~1"=="" goto run
if /i "%~1"=="/fast" (
    set "PS_ARGS=%PS_ARGS% -Limit 3000"
    shift
    goto parse
)
if /i "%~1"=="/3000" (
    set "PS_ARGS=%PS_ARGS% -Limit 3000"
    shift
    goto parse
)
if /i "%~1"=="/used" (
    set "PS_ARGS=%PS_ARGS% -Used"
    shift
    goto parse
)
if /i "%~1"=="/book" (
    set "PS_ARGS=%PS_ARGS% -Book"
    shift
    goto parse
)
if /i "%~1"=="/check" (
    set "PS_ARGS=%PS_ARGS% -Check"
    shift
    goto parse
)
shift
goto parse

:run
echo Running VIctory-NVIDIA-AMD Pipeline Warm-Up (%PS_ARGS%)...
powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%" %PS_ARGS%
set "RC=%errorlevel%"
echo %CMDCMDLINE% | findstr /i /c:"%~nx0" >nul && pause
exit /b %RC%
