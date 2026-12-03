# Removes the Startup shortcut and the Settings > Apps entry, stops the running switcher and deletes its folder (%LOCALAPPDATA%\HeadsetAutoSwitch).
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'HeadsetAutoSwitch.lnk'
Remove-Item $lnk -ErrorAction SilentlyContinue
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\HeadsetAutoSwitch' -Recurse -ErrorAction SilentlyContinue  # Settings > Apps entry
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*-File*headset-auto-switch.ps1*' -and $_.ProcessId -ne $PID } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force; Write-Host "Stopped PID $($_.ProcessId)" }
$dest = Join-Path $env:LOCALAPPDATA 'HeadsetAutoSwitch'
Set-Location $env:TEMP  # leave the folder before deleting it
# The folder itself may stay (empty) if this was started from inside it; its files are gone either way.
Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'Kaldırıldı / uninstalled.'
