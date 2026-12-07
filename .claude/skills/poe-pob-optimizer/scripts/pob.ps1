param(
  [Parameter(Mandatory)] [string]$build,   # .xml or .code (PoB export code) file
  [string]$lua = '',                       # extra Lua script: a name in scripts\lua (e.g. 'export') or a full path
  [string]$items = '',                     # optional LABEL items file -> one ITEM line per single-item swap
  [string]$out = '',                       # output log (default: <work>\<lua>_<tag>.txt)
  [string]$work = '',                      # workspace dir (EXP_DIR); default: folder of the build file
  [string]$tag = '',                       # EXP_TAG; default: build file base name
  [hashtable]$vars = @{},                   # extra env vars for the Lua script, e.g. @{ MYTAG='mine'; TARGET=120 }
  [string]$pob = ''
)
# Runs PoB headlessly in a fresh powershell process (one build per process) and prints the log.
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$build = (Resolve-Path $build).Path
if (-not $work) { $work = Split-Path -Parent $build }
$work = (Resolve-Path $work).Path
if (-not $tag) { $tag = [IO.Path]::GetFileNameWithoutExtension($build) }
if ($build -like '*.code' -or $build -like '*.txt') {
  $xml = Join-Path $work "$tag.xml"
  & (Join-Path $here 'decode.ps1') $build $xml | Out-Null
  $build = $xml
}
if ($lua -and -not (Test-Path $lua)) { $lua = Join-Path $here "lua\$lua.lua" }
if ($lua) { $lua = (Resolve-Path $lua).Path }
if ($items) { $items = (Resolve-Path $items).Path }
if (-not $out) { $n = if ($lua) { [IO.Path]::GetFileNameWithoutExtension($lua) } elseif ($items) { 'swap' } else { 'base' }; $out = Join-Path $work "${n}_$tag.txt" }
elseif (-not [IO.Path]::IsPathRooted($out)) { $out = Join-Path $work $out }
$env:EXP_DIR = $work; $env:EXP_TAG = $tag; $env:HL_DIR = Join-Path $here 'lua'
foreach ($k in $vars.Keys) { Set-Item "env:$k" ([string]$vars[$k]) }
$a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $here 'run.ps1'), '-build', $build, '-out', $out)
if ($items) { $a += @('-items', $items) }
if ($lua) { $a += @('-extra', $lua) }
if ($pob) { $a += @('-pob', $pob) }
if (Test-Path $out) { Remove-Item $out }
$status = & powershell.exe @a   # child process: Add-Type/LuaJIT state can't be reused, so one process per run
Write-Output "== host: $status   log: $out"
if (Test-Path $out) { Get-Content $out } else { Write-Output "no output log" }
