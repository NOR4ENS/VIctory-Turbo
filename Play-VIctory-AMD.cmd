@echo off
setlocal EnableExtensions
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\play.ps1" -Mode default -GameExe "%~1"
set "RC=%errorlevel%"
if not "%RC%"=="0" pause
exit /b %RC%
