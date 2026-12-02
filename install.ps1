# Sets up headset-auto-switch.ps1 to run hidden at every sign-in (shortcut in your Startup folder)
# and starts it now. Easiest: double-click install.cmd and answer the two questions.
# Downloads HeadsetControl from its official GitHub releases if it is not here yet.
# Non-interactive (any parameter you give is passed on to headset-auto-switch.ps1):
#   powershell -ExecutionPolicy Bypass -File install.ps1 -HeadsetOutput '*(My Headset)' -SpeakerOutput '*(Speakers)'

param(
    [string]$HeadsetOutput, [string]$SpeakerOutput, [string]$Headset, [string]$HeadsetControl, [int]$Interval
)
$ErrorActionPreference = 'Stop'
$script = Join-Path $PSScriptRoot 'headset-auto-switch.ps1'
$interactive = -not ($HeadsetOutput -and $SpeakerOutput)
Get-ChildItem $PSScriptRoot -File | Unblock-File  # files from a downloaded ZIP are marked as "from the internet"

# 1. HeadsetControl
$exe = $(if ($HeadsetControl) { $HeadsetControl } else {
    @('headsetcontrol.exe', 'headsetcontrol-windows-x86_64.exe') | ForEach-Object { Join-Path $PSScriptRoot $_ } |
        Where-Object { Test-Path $_ } | Select-Object -First 1 })
if (-not $exe) { $exe = (Get-Command headsetcontrol -ErrorAction SilentlyContinue).Source }
if (-not $exe) {
    Write-Host 'Downloading HeadsetControl from github.com/Sapd/HeadsetControl ...'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $rel = Invoke-RestMethod 'https://api.github.com/repos/Sapd/HeadsetControl/releases/latest'
    $asset = $rel.assets | Where-Object { $_.name -eq 'headsetcontrol-windows-x86_64.exe' }
    if (-not $asset) { throw 'No Windows build in the latest HeadsetControl release. Download it by hand (see README).' }
    $exe = Join-Path $PSScriptRoot 'headsetcontrol.exe'
    Invoke-WebRequest $asset.browser_download_url -OutFile $exe -UseBasicParsing
    # GitHub publishes a sha256 for each release file: check the download is complete and unchanged.
    if ($asset.digest -and ('sha256:' + (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()) -ne $asset.digest) {
        Remove-Item $exe; throw 'Downloaded HeadsetControl does not match its published checksum.'
    }
    Write-Host "HeadsetControl $($rel.tag_name) saved."
}

# 2. Which Windows outputs are the headset and the speakers
if ($interactive) {
    $names = @(& $script -List)
    if ($names.Count -lt 2) { throw 'Found fewer than 2 audio outputs. Plug in / turn on your devices and try again.' }
    $products = @()
    try { $products = @((& $exe -b -o json 2>$null | Out-String | ConvertFrom-Json).devices | Where-Object { $_.battery } | ForEach-Object { $_.product }) } catch {}
    if (-not $products) { Write-Host 'HeadsetControl does not see a headset right now (is it on?). You can still pick it below.' -ForegroundColor Yellow }

    function Pick($question, $default) {
        Write-Host ''
        for ($i = 0; $i -lt $names.Count; $i++) { Write-Host "  $($i + 1)) $($names[$i])" }
        while ($true) {
            $a = Read-Host "$question [$($default + 1)]"
            if (-not $a) { return $names[$default] }
            if ($a -match '^\d+$' -and [int]$a -ge 1 -and [int]$a -le $names.Count) { return $names[[int]$a - 1] }
        }
    }
    # Match by the part in brackets, e.g. "*(Realtek(R) Audio)": the prefix (e.g. "Speakers") is in the Windows language.
    function Pattern($name) {
        $i = $name.IndexOf('(')
        if ($i -lt 0) { return [WildcardPattern]::Escape($name) }
        return '*' + [WildcardPattern]::Escape($name.Substring($i))
    }

    $guess = 0
    for ($i = 0; $i -lt $names.Count; $i++) { if ($products | Where-Object { $names[$i] -like "*$_*" }) { $guess = $i; break } }
    $h = Pick 'Number of your HEADSET' $guess
    $sp = Pick 'Number of your SPEAKERS' $(if ($names[0] -eq $h) { 1 } else { 0 })
    $PSBoundParameters['HeadsetOutput'] = Pattern $h
    $PSBoundParameters['SpeakerOutput'] = Pattern $sp
}

# 3. Startup shortcut, then (re)start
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
Write-Host ''
Write-Host 'Installed and running. It starts by itself at every sign-in.' -ForegroundColor Green
Write-Host "Turn your headset off and on to try it. Log: $(Join-Path $PSScriptRoot 'headset-auto-switch.log')"
