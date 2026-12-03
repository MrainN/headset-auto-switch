# Switches the default Windows audio output to your wireless headset when it is on,
# and back to your speakers when it is off. Headset state comes from HeadsetControl.
# Bluetooth headphones: connecting them switches to them, and while they are connected
# turning the headset off goes to them instead of the speakers. Whatever changed last wins.
# It only switches when something changes, so a device you pick by hand stays.
#
# Try once:      powershell -ExecutionPolicy Bypass -File headset-auto-switch.ps1 -Once
# List outputs:  powershell -ExecutionPolicy Bypass -File headset-auto-switch.ps1 -List

param(
    [string]$HeadsetOutput = '*(SteelSeries Arctis Nova 5)',  # Windows output name (wildcards ok)
    [string]$SpeakerOutput = '*(Realtek(R) Audio)',          # Windows output name (wildcards ok)
    [string]$Headset = '*',     # HeadsetControl device/product name; '*' = first device that reports battery
    [string]$HeadsetControl = '',  # path to headsetcontrol.exe; empty = next to this script, then PATH
    [int]$Interval = 1,         # seconds between checks
    [int]$Bluetooth = 1,        # 1 = follow Bluetooth headphones (see top), 0 = ignore them
    [switch]$Once,
    [switch]$List
)

$Log = Join-Path $PSScriptRoot 'headset-auto-switch.log'

function Get-Outputs {
    # Active render endpoints have instance ids like SWD\MMDEVAPI\{0.0.0....}; capture devices are {0.0.1....}.
    Get-PnpDevice -Class AudioEndpoint -PresentOnly | Where-Object { $_.InstanceId -like 'SWD\MMDEVAPI\{0.0.0.*' }
}

if ($List) { Get-Outputs | ForEach-Object { $_.FriendlyName }; return }

if (-not $HeadsetControl) {
    $HeadsetControl = @((Join-Path $PSScriptRoot 'headsetcontrol.exe'), (Join-Path $PSScriptRoot 'headsetcontrol-windows-x86_64.exe')) |
        Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $HeadsetControl) { $HeadsetControl = (Get-Command headsetcontrol -ErrorAction SilentlyContinue).Source }
}

$script:lastLine = $null
function Write-Log($msg) {
    if ($msg -eq $script:lastLine) { return }  # same message as last time: do not repeat it every second
    $script:lastLine = $msg
    if ((Test-Path $Log) -and (Get-Item $Log).Length -gt 1MB) { Move-Item $Log "$Log.old" -Force }
    Add-Content $Log "$(Get-Date -f 'yyyy-MM-dd HH:mm:ss') $msg"
}

if (-not $HeadsetControl) { Write-Log 'ERROR: headsetcontrol.exe not found (put it next to this script or on PATH)'; exit 1 }

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
[Guid("f8679f50-850a-41cf-9c72-430f290290c8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
interface IPolicyConfig {
    // Order matters (vtable); the first 10 methods are never called.
    [PreserveSig] int GetMixFormat(); [PreserveSig] int GetDeviceFormat(); [PreserveSig] int ResetDeviceFormat();
    [PreserveSig] int SetDeviceFormat(); [PreserveSig] int GetProcessingPeriod(); [PreserveSig] int SetProcessingPeriod();
    [PreserveSig] int GetShareMode(); [PreserveSig] int SetShareMode(); [PreserveSig] int GetPropertyValue();
    [PreserveSig] int SetPropertyValue();
    [PreserveSig] int SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role);
}
[ComImport, Guid("870af99c-171d-4f9e-af0d-e63df40c2bc9")] class PolicyConfigClient {}
public static class AudioDefault {
    public static void Set(string id) {
        var p = (IPolicyConfig)new PolicyConfigClient();
        for (int role = 0; role < 3; role++) Marshal.ThrowExceptionForHR(p.SetDefaultEndpoint(id, role));
    }
}
'@

function Get-OutputId($name) {
    # Look the id up by name each time: Windows can give a device a new id after it is re-detected.
    $d = Get-Outputs | Where-Object { $_.FriendlyName -like $name } | Select-Object -First 1
    if (-not $d) { throw "output not found: $name (run with -List to see names)" }
    return $d.InstanceId.Substring(13)
}

function Get-BluetoothOutput {
    # Id of a connected Bluetooth stereo output, or ''. Read from the registry: Get-PnpDeviceProperty is too slow
    # to call every second. Enumerator BTHENUM = Bluetooth stereo; BTHHFENUM (hands-free, call quality) is left out.
    # DeviceState low bits: 1 = active, 4 = not present, 8 = unplugged.
    foreach ($k in Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render') {
        if (((Get-ItemProperty $k.PSPath).DeviceState -band 0xF) -ne 1) { continue }
        $props = Get-ItemProperty (Join-Path $k.PSPath 'Properties') -ErrorAction SilentlyContinue
        if ($props.'{a45c254e-df1c-4efd-8020-67d146a850e0},24' -eq 'BTHENUM') { return '{0.0.0.00000000}.' + $k.PSChildName }
    }
    return ''
}

function Test-HeadsetOn {
    try { $j = & $HeadsetControl -b -o json 2>$null | Out-String | ConvertFrom-Json } catch { return $false }
    $d = @($j.devices) | Where-Object { $_.battery -and ($_.product -like $Headset -or $_.device -like $Headset) } | Select-Object -First 1
    return [bool]($d -and $d.battery.status -in 'BATTERY_AVAILABLE', 'BATTERY_CHARGING')
}

$headsetOn = $null  # last accepted headset state; $null = first round
$bt = ''            # id of the connected Bluetooth output, '' = none
$want = $null       # 'headset', 'speaker' or 'bluetooth' still to be switched to
$offReads = 0
do {
    $on = Test-HeadsetOn
    # Need 2 "off" reads in a row: one failed HeadsetControl read (HID busy) should not flip the output.
    $offReads = $(if ($on) { 0 } else { $offReads + 1 })
    $btNow = $(if ($Bluetooth) { Get-BluetoothOutput } else { '' })
    if ($headsetOn -eq $null) {
        $want = $(if ($on) { 'headset' } elseif ($btNow) { 'bluetooth' } else { 'speaker' })
        $headsetOn = $on
    } else {
        if ($on -and -not $headsetOn) { $headsetOn = $true; $want = 'headset' }
        elseif (-not $on -and $headsetOn -and $offReads -ge 2) {
            $headsetOn = $false; $want = $(if ($btNow) { 'bluetooth' } else { 'speaker' })
        }
        if ($btNow -ne $bt) {  # Bluetooth connected (or another one), or disconnected
            $want = $(if ($btNow) { 'bluetooth' } elseif ($headsetOn) { 'headset' } else { 'speaker' })
        }
    }
    $bt = $btNow
    if ($want) {
        try {
            switch ($want) {
                'headset'   { [AudioDefault]::Set((Get-OutputId $HeadsetOutput)); $name = $HeadsetOutput }
                'speaker'   { [AudioDefault]::Set((Get-OutputId $SpeakerOutput)); $name = $SpeakerOutput }
                'bluetooth' { [AudioDefault]::Set($bt); $name = "Bluetooth $bt" }
            }
            Write-Log "switched to: $name"
            $want = $null
        } catch { Write-Log "ERROR: $_" }  # device may be missing right now; retry next round
    }
    if (-not $Once) { Start-Sleep -Seconds $Interval }
} until ($Once)
