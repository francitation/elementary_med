Add-Type -AssemblyName System.IO.Compression.FileSystem
$directory = 'build_today/bancos_pendientes'
$result = @{}
Get-ChildItem $directory -Filter '*.docx' | ForEach-Object {
  $zip = [IO.Compression.ZipFile]::OpenRead($_.FullName)
  try {
    $reader = [IO.StreamReader]::new($zip.GetEntry('word/document.xml').Open())
    [xml]$doc = $reader.ReadToEnd()
    $reader.Dispose()
    $ns = [Xml.XmlNamespaceManager]::new($doc.NameTable)
    $ns.AddNamespace('w', 'http://schemas.openxmlformats.org/wordprocessingml/2006/main')
    $lines = [Collections.Generic.List[string]]::new()
    $images = [Collections.Generic.HashSet[int]]::new()
    $current = $null
    foreach ($node in $doc.SelectNodes('//w:body/*', $ns)) {
      $text = ($node.SelectNodes('.//w:t', $ns) | ForEach-Object { $_.InnerText }) -join ''
      if ($text -match '^\s*Pregunta\s+(\d+)\s*$') { $current = [int]$Matches[1] }
      if ($null -ne $current -and ($node.LocalName -eq 'tbl' -or $node.SelectSingleNode('.//w:drawing | .//w:pict | .//w:object', $ns))) { [void]$images.Add($current) }
      if ($text.Length -gt 0) { $lines.Add($text) }
    }
    [IO.File]::WriteAllLines((Join-Path (Resolve-Path $directory) ($_.BaseName + '.txt')), $lines, [Text.UTF8Encoding]::new($false))
    $result[$_.BaseName] = @($images | Sort-Object)
  } finally { $zip.Dispose() }
}
$result | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $directory 'visuales.json') -Encoding utf8
