param(
  [Parameter(Mandatory)] $searchFile,   # JSON array of { name, slot, query } ; query = full trade search body ({"query":{...},"sort":{...}})
  [Parameter(Mandatory)] $outItems,     # LABEL items file (label = <listing id>@<slot>) for pob.ps1 -items
  [Parameter(Mandatory)] $outMeta,      # JSON with price/seller/text per listing id
  [Parameter(Mandatory)] [string]$league,
  [int]$perSearch = 100,
  [switch]$anyStatus                    # default forces status=securable (instant buyout) unless the query sets one
)
# Pulls trade listings and converts them to PoB item text. Rate limits: ~4.5s between fetches; on error waits 60s.
$ua = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Safari/537.36'
$lg = [Uri]::EscapeDataString($league)
$searches = Get-Content $searchFile -Raw | ConvertFrom-Json
$all = @{}; $slotOf = @{}; $searchIds = @{}
foreach ($s in $searches) {
  if (-not $anyStatus -and -not $s.query.query.status) { $s.query.query | Add-Member status ([pscustomobject]@{ option = 'securable' }) -Force }
  $body = $s.query | ConvertTo-Json -Depth 20
  try {
    $r = Invoke-RestMethod -Method Post -Uri "https://www.pathofexile.com/api/trade/search/$lg" -Body $body -ContentType 'application/json' -UserAgent $ua
  } catch { Write-Output "SEARCH ERR $($s.name) : $($_.Exception.Message) $($_.ErrorDetails.Message)"; Start-Sleep 5; continue }
  Write-Output "search $($s.name): total=$($r.total)  https://www.pathofexile.com/trade/search/$lg/$($r.id)"
  $searchIds[$s.name] = $r.id
  $ids = @($r.result | Select-Object -First $perSearch)
  for ($i = 0; $i -lt $ids.Count; $i += 10) {
    $batchIds = @($ids[$i..([Math]::Min($i + 9, $ids.Count - 1))] | Where-Object { -not $all.ContainsKey($_) })
    if (-not $batchIds) { continue }
    Start-Sleep -Milliseconds 4500
    try {
      $f = Invoke-RestMethod -Uri "https://www.pathofexile.com/api/trade/fetch/$($batchIds -join ',')`?query=$($r.id)" -UserAgent $ua
    } catch { Write-Output "FETCH ERR $($_.Exception.Message)"; Start-Sleep 60; continue }
    foreach ($res in $f.result) { if ($res) { $all[$res.id] = $res; $slotOf[$res.id] = $s.slot } }
  }
  Start-Sleep 2
}
$sb = New-Object Text.StringBuilder
$meta = New-Object System.Collections.ArrayList
$desc = { param($m) if ($m -is [string]) { $m } else { $m.description } }
foreach ($res in $all.Values) {
  $it = $res.item
  $lines = @("Rarity: $($it.rarity.ToUpper())")
  if ($it.name) { $lines += $it.name }
  $lines += $it.typeLine
  $q = ($it.properties | Where-Object { $_.name -eq 'Quality' } | ForEach-Object { $_.values[0][0] }) -replace '[^\d]', ''
  if ($q) { $lines += "Quality: $q" }
  foreach ($inf in @('shaper', 'elder', 'crusader', 'redeemer', 'hunter', 'warlord')) { if ($it.influences.$inf) { $lines += ((Get-Culture).TextInfo.ToTitleCase($inf) + ' Item') } }
  if ($it.searing) { $lines += 'Searing Exarch Item' }; if ($it.tangled) { $lines += 'Eater of Worlds Item' }
  if ($it.sockets) {
    $sock = ''; $prev = -1
    foreach ($so in $it.sockets) { if ($sock) { $sock += $(if ($so.group -eq $prev) { '-' } else { ' ' }) }; $sock += $so.sColour; $prev = $so.group }
    $lines += "Sockets: $sock"
  }
  $lines += "Item Level: $($it.ilvl)"
  $impl = @(@($it.enchantMods | Where-Object { $_ } | ForEach-Object { "{crafted}" + (& $desc $_) }) + @($it.implicitMods | Where-Object { $_ } | ForEach-Object { & $desc $_ }))
  $lines += "Implicits: $($impl.Count)"
  foreach ($l in $impl) { $lines += ($l -split "`n") }
  foreach ($grp in @(@($it.fracturedMods), @($it.explicitMods), @($it.craftedMods))) {
    foreach ($m in $grp) { if (-not $m) { continue }
      $txt = & $desc $m; $dom = if ($m -is [string]) { '' } else { $m.domain }
      foreach ($ln in ($txt -split "`n")) { $lines += $(if ($dom -eq 'crafted') { "{crafted}$ln" } elseif ($dom -eq 'fractured') { "{fractured}$ln" } else { $ln }) }
    }
  }
  if ($it.corrupted) { $lines += 'Corrupted' }
  $text = ($lines | Where-Object { $_ -ne $null }) -join "`n"
  [void]$sb.Append("LABEL:$($res.id)@$($slotOf[$res.id])`n$text`n#####`n")
  [void]$meta.Add([pscustomobject]@{
    id = $res.id; slot = $slotOf[$res.id]; name = "$($it.name) $($it.typeLine)".Trim(); price = "$($res.listing.price.amount) $($res.listing.price.currency)"
    amount = $res.listing.price.amount; currency = $res.listing.price.currency; text = $text
  })
}
[IO.File]::WriteAllText($outItems, $sb.ToString())
ConvertTo-Json -InputObject $meta.ToArray() -Depth 4 | Out-File -Encoding utf8 $outMeta
Write-Output "items: $($all.Count) -> $outItems"
