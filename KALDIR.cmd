@echo off
set "u=%~dp0dosyalar\uninstall.ps1"
if not exist "%u%" set "u=%~dp0uninstall.ps1"
rem One line: uninstall.ps1 may delete this file, cmd must not read further. cd: do not keep the folder in use.
cd /d "%TEMP%" & powershell -NoProfile -ExecutionPolicy Bypass -File "%u%" & pause & exit /b
