# Installs headset-auto-switch.ps1 into %LOCALAPPDATA%\HeadsetAutoSwitch, makes it run hidden at every
# sign-in (shortcut in your Startup folder) and starts it now. Easiest: double-click KURULUM.cmd.
# Downloads HeadsetControl from its official GitHub releases if it is not here yet.
# Non-interactive (any parameter you give is passed on to headset-auto-switch.ps1):
#   powershell -ExecutionPolicy Bypass -File install.ps1 -HeadsetOutput '*(My Headset)' -SpeakerOutput '*(Speakers)'

param(
    [string]$HeadsetOutput, [string]$SpeakerOutput, [string]$Headset, [string]$HeadsetControl, [int]$Interval, [int]$Bluetooth
)
$ErrorActionPreference = 'Stop'
$dest = Join-Path $env:LOCALAPPDATA 'HeadsetAutoSwitch'
$script = Join-Path $dest 'headset-auto-switch.ps1'
$interactive = -not ($HeadsetOutput -and $SpeakerOutput)
$top = Split-Path $PSScriptRoot  # the extracted folder, with KURULUM.cmd / KALDIR.cmd
Get-ChildItem $PSScriptRoot, $top -File | Unblock-File  # files from a downloaded ZIP are marked as "from the internet"

# 1. Stop a running copy (its files are about to be replaced), then copy the scripts to their own folder,
#    so the downloaded folder can be moved or deleted afterwards.
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like '*-File*headset-auto-switch.ps1*' -and $_.ProcessId -ne $PID } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
New-Item -ItemType Directory -Force $dest | Out-Null
if ($PSScriptRoot -ne $dest) {
    foreach ($f in 'headset-auto-switch.ps1', 'uninstall.ps1') { Copy-Item (Join-Path $PSScriptRoot $f) $dest -Force }
    Copy-Item (Join-Path $top 'KALDIR.cmd') $dest -Force
    Remove-Item (Join-Path $dest 'uninstall.cmd') -ErrorAction SilentlyContinue  # left by v1.0.0
}

# 2. HeadsetControl: the given path, one next to install.ps1 or already installed, else download it.
if (-not $HeadsetControl) {
    $found = @((Join-Path $PSScriptRoot 'headsetcontrol.exe'), (Join-Path $PSScriptRoot 'headsetcontrol-windows-x86_64.exe'), (Join-Path $dest 'headsetcontrol.exe')) |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    $exe = Join-Path $dest 'headsetcontrol.exe'
    if ($found -and $found -ne $exe) { Copy-Item $found $exe -Force }
    if (-not $found) {
        Write-Host 'HeadsetControl indiriliyor / downloading (github.com/Sapd/HeadsetControl) ...'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $rel = Invoke-RestMethod 'https://api.github.com/repos/Sapd/HeadsetControl/releases/latest'
        $asset = $rel.assets | Where-Object { $_.name -eq 'headsetcontrol-windows-x86_64.exe' }
        if (-not $asset) { throw 'No Windows build in the latest HeadsetControl release. Download it by hand (see README).' }
        Invoke-WebRequest $asset.browser_download_url -OutFile $exe -UseBasicParsing
        # GitHub publishes a sha256 for each release file: check the download is complete and unchanged.
        if ($asset.digest -and ('sha256:' + (Get-FileHash $exe -Algorithm SHA256).Hash.ToLower()) -ne $asset.digest) {
            Remove-Item $exe; throw 'Downloaded HeadsetControl does not match its published checksum.'
        }
        Write-Host "HeadsetControl $($rel.tag_name) OK."
    }
} else { $exe = $HeadsetControl }

# 3. Which Windows outputs are the headset and the speakers
if ($interactive) {
    $names = @(& $script -List)
    if ($names.Count -lt 2) { throw 'En az 2 ses çıkışı bulunamadı / found fewer than 2 audio outputs.' }
    $products = @()
    try { $products = @((& $exe -b -o json 2>$null | Out-String | ConvertFrom-Json).devices | Where-Object { $_.battery } | ForEach-Object { $_.product }) } catch {}
    if (-not $products) { Write-Host 'HeadsetControl şu an kulaklık görmüyor (açık mı?). Yine de aşağıdan seçebilirsin. / No headset seen right now (is it on?).' -ForegroundColor Yellow }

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

    Write-Host ''
    Write-Host 'Köşeli parantezdeki tahmin doğruysa Enter''a bas. / If the guess in [ ] is right, press Enter.'
    $guess = 0
    for ($i = 0; $i -lt $names.Count; $i++) { if ($products | Where-Object { $names[$i] -like "*$_*" }) { $guess = $i; break } }
    $h = Pick 'KULAKLIĞIN numarası / number of your HEADSET' $guess
    $sp = Pick 'HOPARLÖRÜN numarası / number of your SPEAKERS' $(if ($names[0] -eq $h) { 1 } else { 0 })
    $PSBoundParameters['HeadsetOutput'] = Pattern $h
    $PSBoundParameters['SpeakerOutput'] = Pattern $sp
    Write-Host ''
    $b = Read-Host 'Bluetooth kulaklık bağlanınca ona geçilsin mi? / Switch to Bluetooth headphones when they connect? (E/H, Y/N) [E]'
    if ($b -match '^\s*[hHnN]') { $PSBoundParameters['Bluetooth'] = 0 }
}

# 4. Startup shortcut, then start
$extra = ($PSBoundParameters.GetEnumerator() | ForEach-Object { "-$($_.Key) `"$($_.Value)`"" }) -join ' '
$args_ = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`" $extra".Trim()

$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'HeadsetAutoSwitch.lnk'
$s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$s.TargetPath = (Get-Command powershell.exe).Source
$s.Arguments = $args_
$s.WorkingDirectory = $dest
$s.WindowStyle = 7  # minimized
$s.Save()

# 5. Entry in Settings > Apps, so it can be removed from there too (per user, no admin needed).
#    REG_SZ does not expand %LOCALAPPDATA%: write the full path.
$un = "`"$($s.TargetPath)`" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$(Join-Path $dest 'uninstall.ps1')`""
$key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\HeadsetAutoSwitch'
New-Item $key -Force | Out-Null
@{ DisplayName = 'Kulaklık Otomatik Geçiş'; DisplayVersion = '1.0.2'; Publisher = 'MrainN'
   UninstallString = $un; QuietUninstallString = $un; InstallLocation = $dest
   DisplayIcon = Join-Path $env:SystemRoot 'System32\SndVol.exe'
   URLInfoAbout = 'https://github.com/MrainN/headset-auto-switch' }.GetEnumerator() |
    ForEach-Object { Set-ItemProperty $key $_.Key $_.Value }
Set-ItemProperty $key NoModify 1 -Type DWord
Set-ItemProperty $key NoRepair 1 -Type DWord

Start-Process $s.TargetPath $args_ -WindowStyle Hidden
Write-Host ''
Write-Host 'Kuruldu ve çalışıyor; her oturum açılışında kendiliğinden başlar. İndirdiğin klasörü silebilirsin.' -ForegroundColor Green
Write-Host 'Installed and running; starts by itself at every sign-in. You can delete the downloaded folder.' -ForegroundColor Green
Write-Host "Denemek için kulaklığı kapatıp aç / turn the headset off and on to try. Log: $(Join-Path $dest 'headset-auto-switch.log')"
