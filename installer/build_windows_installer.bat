@echo off
rem Double-click on Windows to build C-Billing-Setup.exe.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_windows_installer.ps1"
if errorlevel 1 (
  echo.
  echo Build failed. See the message above.
) else (
  explorer /select,"%~dp0..\build\windows\installer\C-Billing-Setup.exe"
)
pause
