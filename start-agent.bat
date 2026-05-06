@echo off
chcp 65001 >nul
cd /d "%~dp0"

set "PROJECT_ROOT=%CD%"
set "SOURCE_PS=%~dp0start-agent.ps1"
set "TEMP_PS=%TEMP%\desktop-guide-agent-start-agent.ps1"

powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Get-Content -LiteralPath $env:SOURCE_PS -Raw -Encoding UTF8 | Set-Content -LiteralPath $env:TEMP_PS -Encoding UTF8"
if errorlevel 1 (
  echo Failed to prepare PowerShell launcher.
  echo Press any key to close this window...
  pause >nul
  exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%TEMP_PS%" -ProjectRoot "%PROJECT_ROOT%"
set "EXIT_CODE=%ERRORLEVEL%"
echo.
pause
exit /b %EXIT_CODE%
