# Removes the Startup shortcut and stops the running switcher.
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'HeadsetAutoSwitch.lnk'
Remove-Item $lnk -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*-File*headset-auto-switch.ps1*' -and $_.ProcessId -ne $PID } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force; Write-Host "Stopped PID $($_.ProcessId)" }
Write-Host 'Uninstalled.'
