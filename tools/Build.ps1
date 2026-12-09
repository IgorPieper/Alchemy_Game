param([ValidateSet('Windows', 'Android', 'All')][string]$Target = 'All')
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
$originalAppData = $env:APPDATA
try {
    $env:APPDATA = Join-Path (Get-Location) '.tools/userdata'
    New-Item -ItemType Directory -Force $env:APPDATA, 'builds/windows', 'builds/android' | Out-Null
    $engine = '.tools/godot/Godot_v4.7.2-stable_win64_console.exe'
    if (-not (Test-Path -LiteralPath $engine)) { throw 'Run python tools/setup.py first.' }
    $output = & $engine --headless --path . --editor --import --quit 2>&1
    if ($LASTEXITCODE -ne 0 -or ($output -match 'SCRIPT ERROR:')) { $output; throw 'Import failed' }
    $prepared = & $engine --headless --path . --script tools/prepare_art.gd 2>&1
    if ($LASTEXITCODE -ne 0 -or ($prepared -match 'ERROR:')) { $prepared; throw 'Artwork preparation failed' }
    $prepared | Write-Output
    $presets = @()
    if ($Target -in @('Windows', 'All')) { $presets += @{Name='Windows'; Mode='--export-release'; File='builds/windows/Alchemy.exe'} }
    if ($Target -in @('Android', 'All')) { $presets += @{Name='Android APK'; Mode='--export-debug'; File='builds/android/Alchemy.apk'} }
    foreach ($preset in $presets) {
        Write-Output "Building locally: $($preset.Name)"
        $started = Get-Date
        $output = & $engine --headless --path . $preset.Mode $preset.Name 2>&1
        $code = $LASTEXITCODE
        $log = Join-Path '.tools' ($preset.Name.Replace(' ', '-') + '-build.log')
        $output | Set-Content -LiteralPath $log
        if ($code -ne 0 -or ($output -match 'ERROR:|failed\.') -or -not (Test-Path -LiteralPath $preset.File)) {
            $output | Select-Object -Last 35 | Write-Output
            throw "Build failed: $($preset.Name); see $log"
        }
        if ((Get-Item -LiteralPath $preset.File).LastWriteTime -lt $started.AddSeconds(-2)) { throw 'Build did not update output' }
        Get-Item -LiteralPath $preset.File | Select-Object FullName, Length
    }
} finally {
    $env:APPDATA = $originalAppData
    Pop-Location
}
