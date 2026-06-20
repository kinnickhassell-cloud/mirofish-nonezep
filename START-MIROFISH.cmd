@echo off
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start-local.ps1" -OpenBrowser
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" (
  echo MiroFish startup failed with exit code %EXIT_CODE%. Check logs\local-start.
  pause
  exit /b %EXIT_CODE%
)
echo MiroFish startup finished. You can close this window.
pause
