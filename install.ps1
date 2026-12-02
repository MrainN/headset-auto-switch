# Starts headset-auto-switch.ps1 hidden at every sign-in (shortcut in your Startup folder),
# and starts it now. Any parameter you give is passed on, for example:
#   powershell -ExecutionPolicy Bypass -File install.ps1 -HeadsetOutput '*(My Headset)' -SpeakerOutput '*(Speakers)'

param(
    [string]$HeadsetOutput, [string]$SpeakerOutput, [string]$Headset, [string]$HeadsetControl, [int]$Interval
)

$script = Join-Path $PSScriptRoot 'headset-auto-switch.ps1'
$extra = ($PSBoundParameters.GetEnumerator() | ForEach-Object { "-$($_.Key) `"$($_.Value)`"" }) -join ' '
$args_ = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`" $extra".Trim()

$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'HeadsetAutoSwitch.lnk'
$s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$s.TargetPath = (Get-Command powershell.exe).Source
$s.Arguments = $args_
$s.WorkingDirectory = $PSScriptRoot
$s.WindowStyle = 7  # minimized
$s.Save()

# Stop a running copy first, so a reinstall with new names does not leave the old one running.
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*-File*headset-auto-switch.ps1*' -and $_.ProcessId -ne $PID } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
Start-Process $s.TargetPath $args_ -WindowStyle Hidden
Write-Host "Installed: $lnk"
Write-Host "Running now. Log: $(Join-Path $PSScriptRoot 'headset-auto-switch.log')"
