param(
  [Parameter(Mandatory)] [string]$label,
  [Parameter(Mandatory)] [string]$queryJson,   # the inner "query" object only, e.g. '{"name":"Cinderswallow Urn","type":"Silver Flask"}'
  [Parameter(Mandatory)] [string]$league,
  [int]$n = 10,
  [string]$status = 'securable'                # securable = instant buyout; 'online' / 'any' for everything
)
# Quick cheapest-first price check. Prints price, name and all mods of the first $n listings.
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36'
$lg = [Uri]::EscapeDataString($league)
$q = $queryJson.Trim(); $q = $q.Substring(0, $q.Length - 1)   # drop the final } (TrimEnd('}') would strip nested braces too)
$body = '{"query":' + $q + ',"status":{"option":"' + $status + '"}},"sort":{"price":"asc"}}'
try { $r = Invoke-RestMethod -Method Post -Uri "https://www.pathofexile.com/api/trade/search/$lg" -Body $body -ContentType 'application/json' -UserAgent $ua }
catch { Write-Output "ERR $label $($_.ErrorDetails.Message)"; exit }
Write-Output "=== $label total=$($r.total)  https://www.pathofexile.com/trade/search/$lg/$($r.id)"
$ids = @($r.result | Select-Object -First $n)
if (-not $ids) { exit }
Start-Sleep -Milliseconds 1500
$f = Invoke-RestMethod -Uri "https://www.pathofexile.com/api/trade/fetch/$($ids -join ',')?query=$($r.id)" -UserAgent $ua
foreach ($res in $f.result) {
  $it = $res.item
  $mods = @($it.implicitMods) + @($it.explicitMods) + @($it.craftedMods) + @($it.enchantMods) + @($it.fracturedMods) | Where-Object { $_ } | ForEach-Object { if ($_ -is [string]) { $_ } else { $_.description } }
  Write-Output ("{0,6} {1,-8} {2} {3} | {4}" -f $res.listing.price.amount, $res.listing.price.currency, $it.name, $it.typeLine, ($mods -join ' ; '))
}
Start-Sleep 2
