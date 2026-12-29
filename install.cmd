@echo off
setlocal
where powershell >nul 2>nul
if errorlevel 1 (
  echo [error] PowerShell no encontrado.
  exit /b 1
)
powershell -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
exit /b %errorlevel%
