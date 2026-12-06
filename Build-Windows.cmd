@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Build-Windows.ps1" -Target Windows
if errorlevel 1 (
 echo Build failed. Read the error above or dist logs.
) else (
 echo Build finished. Open dist\GlobalDominion.exe.
)
pause
