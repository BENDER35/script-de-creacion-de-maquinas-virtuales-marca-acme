# Instalador Windows (PowerShell) - copia el proyecto a %LOCALAPPDATA%\AcmeVMCreator y crea un shim
$ErrorActionPreference = 'Stop'
$src = Split-Path -Parent $MyInvocation.MyCommand.Path
$dest = Join-Path $env:LOCALAPPDATA 'AcmeVMCreator'
$bin = Join-Path $dest 'bin'
New-Item -ItemType Directory -Force -Path $bin | Out-Null
Copy-Item -Recurse -Force -Path (Join-Path $src '*') -Destination $dest

$shim = @'
@echo off
setlocal
set "ROOT=%LOCALAPPDATA%\AcmeVMCreator"
where wsl.exe >nul 2>nul
if %errorlevel%==0 (
  wsl.exe bash -lc "cd \"$(wslpath -a '%ROOT%')\" && bash ./create_vm.sh %*"
  exit /b %errorlevel%
)
where bash.exe >nul 2>nul
if %errorlevel%==0 (
  bash.exe "%ROOT%\create_vm.sh" %*
  exit /b %errorlevel%
)
echo [error] Se requiere WSL o Git Bash para ejecutar create_vm.sh en Windows.
echo         Tambien puedes usar los scripts .ps1 de scripts/ para espejo.
exit /b 1
'@
Set-Content -Path (Join-Path $bin 'acme-vm-creator.cmd') -Value $shim -Encoding ASCII

$userPath = [Environment]::GetEnvironmentVariable('Path','User')
if ($userPath -notlike "*$bin*") {
  [Environment]::SetEnvironmentVariable('Path', "$userPath;$bin", 'User')
  Write-Host "[ok] Añadido $bin al PATH de usuario. Abre una terminal nueva."
} else {
  Write-Host "[ok] PATH ya contiene $bin"
}
Write-Host "[ok] Instalado en $dest"
Write-Host "Uso: acme-vm-creator --help (requiere WSL/Git Bash para ejecutar el script principal)"
