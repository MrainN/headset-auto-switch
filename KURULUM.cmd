@echo off
if not exist "%~dp0dosyalar\install.ps1" (
  echo Once ZIP dosyasina sag tikla, "Tumunu ayikla" de; sonra cikan klasordeki KURULUM.cmd dosyasina cift tikla.
  echo First right-click the ZIP and choose "Extract All", then double-click KURULUM.cmd in the extracted folder.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0dosyalar\install.ps1"
pause
