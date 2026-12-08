# Removes the Startup shortcut and the Settings > Apps entry, stops the running switcher and deletes its folder (%LOCALAPPDATA%\HeadsetAutoSwitch).
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'HeadsetAutoSwitch.lnk'
Remove-Item $lnk -ErrorAction SilentlyContinue
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\HeadsetAutoSwitch' -Recurse -ErrorAction SilentlyContinue  # Settings > Apps entry
$dest = Join-Path $env:LOCALAPPDATA 'HeadsetAutoSwitch'
# The .exe of this install, and the old PowerShell script of v1.0.x.
Get-CimInstance Win32_Process |
    Where-Object { $_.ProcessId -ne $PID -and (($_.Name -eq 'headset-auto-switch.exe' -and $_.ExecutablePath -eq (Join-Path $dest 'headset-auto-switch.exe')) -or
        ($_.Name -eq 'powershell.exe' -and $_.CommandLine -like '*-File*headset-auto-switch.ps1*')) } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force; Wait-Process -Id $_.ProcessId -Timeout 5 -ErrorAction SilentlyContinue; Write-Host "Stopped PID $($_.ProcessId)" }
Set-Location $env:TEMP  # leave the folder before deleting it
# The folder itself may stay (empty) if this was started from inside it; its files are gone either way.
Remove-Item $dest -Recurse -Force -ErrorAction SilentlyContinue
Write-Host 'Kaldırıldı / uninstalled.'
