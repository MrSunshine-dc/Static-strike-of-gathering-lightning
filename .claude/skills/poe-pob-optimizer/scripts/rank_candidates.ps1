param(
  [Parameter(Mandatory)] $build,               # my build .xml
  [Parameter(Mandatory)] [string[]]$itemFiles, # LABEL files from trade_search.ps1
  [Parameter(Mandatory)] [string[]]$metaFiles, # matching meta JSONs
  [Parameter(Mandatory)] $tag,
  [Parameter(Mandatory)] [double]$chaosPerDiv, # current divine price in chaos
  $work = ''
)
# Swaps every candidate into my build one at a time and ranks them. ok = resists stay >=75 and attributes still met.
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $work) { $work = Split-Path -Parent (Resolve-Path $build).Path }
$sb = New-Object Text.StringBuilder; $seen = @{}
foreach ($fn in $itemFiles) { foreach ($blk in ([IO.File]::ReadAllText($fn) -split "#####`n")) { if ($blk -match '^LABEL:(\S+?)@') { if (-not $seen[$matches[1]]) { $seen[$matches[1]] = 1; [void]$sb.Append($blk.TrimEnd("`n") + "`n#####`n") } } } }
$merged = Join-Path $work "cand_$tag.txt"; [IO.File]::WriteAllText($merged, $sb.ToString())
$out = Join-Path $work "eval_$tag.txt"
& (Join-Path $here 'pob.ps1') -build $build -items $merged -out $out -work $work | Out-Null
$mm = @{}; foreach ($fn in $metaFiles) { $a = Get-Content $fn -Raw | ConvertFrom-Json; foreach ($m in $a) { $mm[$m.id] = $m } }
function Parse($line) { $f = $line -split "`t"; $o = [ordered]@{ label = $f[1] }; foreach ($kv in $f[2..($f.Count - 1)]) { $k, $v = $kv -split '=', 2; $o[$k] = [double]$v }; [pscustomobject]$o }
$lines = Get-Content $out
$base = Parse (($lines | Where-Object { $_ -like 'BASE*' }) -replace '^BASE', "BASE`tbase")
$rows = $lines | Where-Object { $_ -like "ITEM`t*" } | ForEach-Object {
  $r = Parse $_; $id = ($r.label -split '@')[0]; $m = $mm[$id]
  $div = if ($m.currency -eq 'divine') { $m.amount } elseif ($m.currency -eq 'chaos') { [math]::Round($m.amount / $chaosPerDiv, 2) } else { $null }
  $ok = ($r.Fire -ge 75 -and $r.Cold -ge 75 -and $r.Light -ge 75 -and $r.Str -ge $r.ReqStr -and $r.Dex -ge $r.ReqDex -and $r.Int -ge $r.ReqInt)
  [pscustomobject]@{ id = $id; slot = ($r.label -split '@')[1]; name = $m.name; price = $m.price; div = $div; ok = $ok
    dpsPct = [math]::Round(($r.TotalDPS / $base.TotalDPS - 1) * 100, 1); ehpPct = [math]::Round(($r.EHP / $base.EHP - 1) * 100, 1); lifeD = $r.Life - $base.Life }
}
"swap errors: " + @($lines | Where-Object { $_ -like 'ITEMERR*' }).Count
$rows | ConvertTo-Json -Depth 4 | Out-File -Encoding utf8 (Join-Path $work "rows_$tag.json")
$rows | Sort-Object { -$_.dpsPct } | Format-Table ok, dpsPct, ehpPct, lifeD, div, price, slot, name -AutoSize | Out-String -Width 220
