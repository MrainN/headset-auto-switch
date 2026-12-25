# Builds HeadsetAutoSwitch.zip (the release asset) from the repo:
#   HeadsetAutoSwitch\KURULUM.cmd, KALDIR.cmd, OKU BENI.txt
#   HeadsetAutoSwitch\dosyalar\install.ps1, uninstall.ps1, headset-auto-switch.exe (built from rust\), README.md, LICENSE
# Needs the Rust toolchain (cargo). Usage: powershell -ExecutionPolicy Bypass -File build-zip.ps1
$ErrorActionPreference = 'Stop'
$stage = Join-Path ([IO.Path]::GetTempPath()) 'HeadsetAutoSwitch-build'
$root = Join-Path $stage 'HeadsetAutoSwitch'
$zip = Join-Path $PSScriptRoot 'HeadsetAutoSwitch.zip'
$rust = Join-Path $PSScriptRoot 'rust'
# Keep the builder's user folder out of the exe. This variable replaces the rustflags in .cargo\config.toml, so crt-static is repeated.
$env:CARGO_ENCODED_RUSTFLAGS = "-C$([char]31)target-feature=+crt-static$([char]31)--remap-path-prefix=$env:USERPROFILE=~"
Push-Location $rust
try { cargo build --release; if ($LASTEXITCODE) { throw 'cargo build failed' } } finally { Pop-Location }
Remove-Item $stage, $zip -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory (Join-Path $root 'dosyalar') | Out-Null

Copy-Item (Join-Path $PSScriptRoot 'KURULUM.cmd'), (Join-Path $PSScriptRoot 'KALDIR.cmd'), (Join-Path $PSScriptRoot 'OKU BENI.txt') $root
foreach ($f in 'install.ps1', 'uninstall.ps1') { Copy-Item (Join-Path $PSScriptRoot "dosyalar\$f") (Join-Path $root 'dosyalar') }
Copy-Item (Join-Path $rust "target/release/headset-auto-switch.exe") (Join-Path $root 'dosyalar')
Copy-Item (Join-Path $PSScriptRoot 'README.md'), (Join-Path $PSScriptRoot 'LICENSE') (Join-Path $root 'dosyalar')

Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($root, $zip, 'Optimal', $true)  # $true: keep the HeadsetAutoSwitch folder
Remove-Item $stage -Recurse -Force
Write-Host "Built $zip"
