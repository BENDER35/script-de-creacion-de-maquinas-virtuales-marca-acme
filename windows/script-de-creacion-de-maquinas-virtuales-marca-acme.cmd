@echo off
rem Lanzador Windows para script de creacion de maquinas virtuales marca acme (delega en el .ps1 de esta carpeta)
setlocal
powershell -ExecutionPolicy Bypass -File "%~dp0script-de-creacion-de-maquinas-virtuales-marca-acme.ps1" %*
exit /b %ERRORLEVEL%
