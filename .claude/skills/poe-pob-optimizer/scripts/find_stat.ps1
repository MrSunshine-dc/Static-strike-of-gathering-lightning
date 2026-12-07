param([Parameter(Mandatory)] [string]$pattern, [switch]$refresh)
# Find trade stat ids by text (regex, case-insensitive). Caches the trade stats API in %TEMP% for 3 days.
$cache = Join-Path $env:TEMP 'poe_trade_stats.json'
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36'
if ($refresh -or -not (Test-Path $cache) -or ((Get-Date) - (Get-Item $cache).LastWriteTime).TotalDays -gt 3) {
  Invoke-WebRequest -Uri 'https://www.pathofexile.com/api/trade/data/stats' -UserAgent $ua -OutFile $cache -UseBasicParsing
}
$d = Get-Content $cache -Raw -Encoding UTF8 | ConvertFrom-Json
foreach ($grp in $d.result) {
  foreach ($e in $grp.entries) {
    if ($e.text -match $pattern) {
      $opts = if ($e.option) { ' options: ' + (($e.option.options | Select-Object -First 12 | ForEach-Object { "$($_.id)=$($_.text)" }) -join ', ') } else { '' }
      Write-Output ("{0,-34} [{1}] {2}{3}" -f $e.id, $grp.label, $e.text, $opts)
    }
  }
}
