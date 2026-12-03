Add-Type -AssemblyName System.IO.Compression.FileSystem
$result = @{}
Get-ChildItem 'build_today/nuevas_especialidades' -Filter '*.docx' | ForEach-Object {
  $zip = [IO.Compression.ZipFile]::OpenRead($_.FullName)
  try {
    $reader = [IO.StreamReader]::new($zip.GetEntry('word/document.xml').Open())
    [xml]$doc = $reader.ReadToEnd()
    $reader.Dispose()
    $ns = [Xml.XmlNamespaceManager]::new($doc.NameTable)
    $ns.AddNamespace('w', 'http://schemas.openxmlformats.org/wordprocessingml/2006/main')
    $current = $null
    $visual = [Collections.Generic.HashSet[int]]::new()
    foreach ($node in $doc.SelectNodes('//w:body/*', $ns)) {
      $text = ($node.SelectNodes('.//w:t', $ns) | ForEach-Object { $_.InnerText }) -join ''
      if ($text -match '^\s*Pregunta\s+(\d+)\s*$') { $current = [int]$Matches[1] }
      if ($null -ne $current -and ($node.LocalName -eq 'tbl' -or $node.SelectSingleNode('.//w:drawing | .//w:pict | .//w:object', $ns))) { [void]$visual.Add($current) }
    }
    $result[$_.BaseName] = @($visual | Sort-Object)
  } finally { $zip.Dispose() }
}
$result | ConvertTo-Json -Depth 8 | Set-Content 'build_today/nuevas_especialidades/visuales.json' -Encoding utf8
