param($in, $out)
# PoB export code (file) -> build XML (UTF-8, no BOM). Prints XML length.
$s = (Get-Content $in -Raw).Trim().Replace('-', '+').Replace('_', '/'); while ($s.Length % 4) { $s += '=' }
$b = [Convert]::FromBase64String($s); $ms = New-Object IO.MemoryStream(, $b[2..($b.Length - 5)])
$z = New-Object IO.Compression.DeflateStream($ms, [IO.Compression.CompressionMode]::Decompress); $sr = New-Object IO.StreamReader($z); $x = $sr.ReadToEnd()
[IO.File]::WriteAllText($out, $x, (New-Object Text.UTF8Encoding($false))); $x.Length
