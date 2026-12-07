param($build, $items = '', $out, $extra = '', $pob = '')
# Low-level runner: loads one PoB build headlessly in THIS process. Use pob.ps1 instead (it spawns a fresh process per run).
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $pob) { $pob = $env:POB_DIR }
if (-not $pob) { $pob = 'B:\random progreams\pob\Path of Building Community' }
if (-not (Test-Path (Join-Path $pob 'lua51.dll'))) { Write-Output "PoB install not found at '$pob' (needs lua51.dll). Set -pob or `$env:POB_DIR."; exit 1 }
Add-Type -Path (Join-Path $here 'LuaHost.cs')
$env:POB_BUILD = $build; $env:POB_ITEMS = $items; $env:POB_OUT = $out; $env:POB_EXTRA = $extra
$ud = Join-Path $env:TEMP 'pob-headless-userdir'; New-Item -ItemType Directory -Force $ud | Out-Null; $env:POB_USERDIR = $ud + '\'
[LuaHost]::Run($pob, (Join-Path $here 'headless.lua'))
