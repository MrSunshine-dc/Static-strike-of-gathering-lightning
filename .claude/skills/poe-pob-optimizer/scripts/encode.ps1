param($in, $out)
$bytes = [IO.File]::ReadAllBytes($in)
if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { $bytes = $bytes[3..($bytes.Length-1)] }
[xml](([Text.Encoding]::UTF8).GetString($bytes)) | Out-Null   # validate XML
$ms = New-Object IO.MemoryStream
$ms.WriteByte(0x78); $ms.WriteByte(0xDA)
$ds = New-Object IO.Compression.DeflateStream($ms, [IO.Compression.CompressionLevel]::Optimal, $true)
$ds.Write($bytes, 0, $bytes.Length); $ds.Close()
# Adler-32
$a = 1; $b = 0; foreach ($c in $bytes) { $a = ($a + $c) % 65521; $b = ($b + $a) % 65521 }
$ad = [uint32](([int64]$b * 65536) + $a)
$ms.WriteByte(($ad -shr 24) -band 0xFF); $ms.WriteByte(($ad -shr 16) -band 0xFF); $ms.WriteByte(($ad -shr 8) -band 0xFF); $ms.WriteByte($ad -band 0xFF)
$code = [Convert]::ToBase64String($ms.ToArray()).Replace('+','-').Replace('/','_')
[IO.File]::WriteAllText($out, $code)
$code.Length

