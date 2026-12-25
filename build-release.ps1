# Builds BatteryHub and writes the release files (the only files users download) to release\:
#   release\BatteryHub-Taskbar-Setup-v1.0.exe        (x64)
#   release\BatteryHub-Taskbar-Setup-v1.0-arm64.exe  (Windows on ARM)
#   release\SHA256SUMS.txt
# cargo prints progress on stderr, so failures are detected through exit codes.
Set-Location $PSScriptRoot

# MSVC link.exe fails (LNK1104) when the build path gets close to MAX_PATH; build elsewhere then.
if (-not $env:CARGO_TARGET_DIR -and $PSScriptRoot.Length -gt 100) {
    $env:CARGO_TARGET_DIR = Join-Path $env:TEMP 'batteryhub-target'
}

# Two setups, each with its own program embedded: x64 (BatteryHub-Taskbar-Setup-vX.exe) and ARM64
# (BatteryHub-Taskbar-Setup-vX-arm64.exe, built natively for ARM64). ARM64 needs:
# rustup target add aarch64-pc-windows-msvc, and the Visual Studio component
# "MSVC ... ARM64/ARM64EC build tools".
$suffix = @{ 'x86_64-pc-windows-msvc' = ''; 'aarch64-pc-windows-msvc' = '-arm64' }
$setups = @{}
foreach ($triple in $suffix.Keys) {
    cargo build --release --locked --bins --target $triple
    if ($LASTEXITCODE) { throw "cargo build failed ($triple)" }
    $target = (cargo metadata --format-version 1 --no-deps | ConvertFrom-Json).target_directory
    $env:BH_PAYLOAD_DIR = Join-Path $target "$triple\release"
    cargo build --release --locked --manifest-path installer\Cargo.toml --target $triple
    if ($LASTEXITCODE) { throw "setup build failed ($triple)" }
    # The setup is its own cargo project, so it may build into a different target directory.
    $setupTarget = (cargo metadata --format-version 1 --no-deps --manifest-path installer\Cargo.toml | ConvertFrom-Json).target_directory
    $setups[$triple] = Join-Path $setupTarget "$triple\release\BatteryHub-Taskbar-Setup.exe"
}

$version = (Get-Content VERSION -Raw).Trim()
$label = 'v' + ($version -replace '\.0$', '')
Remove-Item release -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory release | Out-Null
foreach ($triple in $suffix.Keys) {
    Copy-Item $setups[$triple] "release\BatteryHub-Taskbar-Setup-$label$($suffix[$triple]).exe"
}
Get-ChildItem release\*.exe | ForEach-Object { '{0}  {1}' -f (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower(), $_.Name } |
    Set-Content release\SHA256SUMS.txt -Encoding ascii

Get-ChildItem release | ForEach-Object { '{0,-40} {1,8:N0} KB' -f $_.Name, ($_.Length / 1KB) }
