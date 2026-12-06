@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-Windows.ps1" -Target Android
if errorlevel 1 (
 echo Build failed. See BUILD.md and dist logs.
) else (
 echo Build finished. Open dist\GlobalDominion.apk.
)
pause
