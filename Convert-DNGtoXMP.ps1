# Convert-DNGtoXMP.ps1 — PS5 compatible (Final)
# Output: .\xmp\<GroupName> - <DNGName>.xmp
# Sets inside XMP:
#   crs:Name     = "GroupName - DNGName"
#   crs:SortName = "GroupName - DNGName"
#   crs:Cluster  = "GroupName"
#   crs:Group    = "GroupName" (rdf:Alt/rdf:li)
# Adds (one-line) right after </crs:ToneCurvePV2012Blue>:
#   <crs:Name><rdf:Alt><rdf:li xml:lang="x-default">...</rdf:li></rdf:Alt></crs:Name>
#   <crs:Group><rdf:Alt><rdf:li xml:lang="x-default">...</rdf:li></rdf:Alt></crs:Group>

param(
  [string]$InFolder  = ".\dng",
  [string]$OutFolder = ".\xmp",
  [string]$GroupName = "",
  [switch]$Recurse
)

Set-StrictMode -Version Latest

# Require exiftool
$exif = Get-Command exiftool -ErrorAction SilentlyContinue
if (-not $exif) {
  Write-Error "exiftool.exe not found. Put exiftool.exe in this folder or install exiftool."
  exit 1
}

# Validate folders
if (-not (Test-Path $InFolder)) { Write-Error "Input folder not found: $InFolder"; exit 1 }
if (-not (Test-Path $OutFolder)) { New-Item -ItemType Directory -Path $OutFolder | Out-Null }

# Collect DNG files (case-insensitive)
$root  = (Resolve-Path $InFolder).Path
$files = Get-ChildItem -Path (Join-Path $root '*') -File -Recurse:$Recurse |
         Where-Object { $_.Extension -match '(?i)\.dng' }
if (-not $files) { Write-Warning "No .dng files found in $InFolder"; exit 0 }

function Escape-Attr([string]$s) {
  if ($null -eq $s) { return "" }
  $s = $s.Replace('&','&amp;').Replace('"','&quot;').Replace('<','&lt;').Replace('>','&gt;')
  return $s
}

function Escape-Text([string]$s) {
  if ($null -eq $s) { return "" }
  $s = $s.Replace('&','&amp;').Replace('<','&lt;').Replace('>','&gt;')
  return $s
}

foreach ($f in $files) {
  $base = [IO.Path]::GetFileNameWithoutExtension($f.Name)
  $nameCore = if ($GroupName) { "$GroupName - ${base}" } else { "${base}" }
  $xmpOut   = Join-Path $OutFolder ($nameCore + ".xmp")

  # Extract XMP from DNG
  $raw = & exiftool -b -XMP --struct $f.FullName
  if (-not $raw) { Write-Warning "No XMP found in $($f.Name)"; continue }
  $xmp = ($raw -join "`n")

  # Ensure crs namespace exists
  if ($xmp -notmatch 'xmlns:crs=') {
    $xmp = $xmp -replace '<rdf:Description', '<rdf:Description xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/"'
  }

  $newNameEsc = (Escape-Attr $nameCore)
  $clusterEsc = (Escape-Attr $GroupName)

  # Minimal crs:Preset block (if missing)
  $presetBlock = @"
<crs:Preset>
  <rdf:Description crs:Name="$newNameEsc" crs:Cluster="$clusterEsc" crs:SortName="$newNameEsc"
                   crs:UUID="" crs:SupportsAmount="true" crs:SupportsColor="true"
                   crs:SupportsMonochrome="true"/>
</crs:Preset>
"@

  if ($xmp -notmatch '<crs:Preset>') {
    $xmp = [regex]::Replace($xmp, '</rdf:Description>', "$presetBlock`n</rdf:Description>", 1)
  } else {
    # Update crs:Name
    if ($xmp -match 'crs:Name="([^"]*)"') {
      $xmp = [regex]::Replace($xmp, 'crs:Name="([^"]*)"', "crs:Name=""$newNameEsc""", 1)
    } else {
      $xmp = [regex]::Replace($xmp, '<crs:Preset>\s*<rdf:Description',
                              '<crs:Preset><rdf:Description crs:Name="' + $newNameEsc + '"', 1)
    }

    # Update crs:SortName (if present)
    if ($xmp -match 'crs:SortName="([^"]*)"') {
      $xmp = [regex]::Replace($xmp, 'crs:SortName="([^"]*)"', "crs:SortName=""$newNameEsc""", 1)
    }

    # Set crs:Cluster / crs:Group attribute if GroupName is provided
    if ($GroupName) {
      if ($xmp -match 'crs:(Cluster|Group)="([^"]*)"') {
        $xmp = [regex]::Replace($xmp, 'crs:(Cluster|Group)="([^"]*)"', "crs:Cluster=""$clusterEsc""", 1)
      } else {
        $xmp = [regex]::Replace($xmp,
          '(<crs:Preset>\s*<rdf:Description[^>]*?)>', ('$1 crs:Cluster="' + $clusterEsc + '">'), 1)
      }
    }
  }

  # Sync crs:Group element (rdf:Alt/rdf:li) with GroupName inside <crs:Preset>
  if ($GroupName) {
    $groupBlock = @"
<crs:Group>
  <rdf:Alt>
    <rdf:li xml:lang="x-default">$clusterEsc</rdf:li>
  </rdf:Alt>
</crs:Group>
"@
    if ($xmp -match '(?s)<crs:Group>\s*<rdf:Alt>\s*<rdf:li[^>]*>.*?</rdf:li>\s*</rdf:Alt>\s*</crs:Group>') {
      $xmp = [regex]::Replace($xmp,
        '(?s)(<crs:Group>\s*<rdf:Alt>\s*<rdf:li[^>]*>)(.*?)(</rdf:li>\s*</rdf:Alt>\s*</crs:Group>)',
        ('$1' + (Escape-Text $GroupName) + '$3'), 1)
    } elseif ($xmp -match '(?s)<crs:Preset>\s*<rdf:Description[^>]*>') {
      $xmp = [regex]::Replace($xmp,
        '(?s)(<crs:Preset>\s*<rdf:Description[^>]*>)(.*?)</rdf:Description>',
        ('$1$2' + "`n" + $groupBlock + "`n</rdf:Description>"), 1)
    } else {
      $xmp = [regex]::Replace($xmp, '</rdf:Description>', "$groupBlock`n</rdf:Description>", 1)
    }
  }

  # === PS5-safe: Insert one-line Name/Group (rdf:Alt) after </crs:ToneCurvePV2012Blue> ===
$nameText  = Escape-Text $nameCore
$groupText = Escape-Text $GroupName

$nameOneLine  = "<crs:Name><rdf:Alt><rdf:li xml:lang=`"x-default`">$nameText</rdf:li></rdf:Alt></crs:Name>"
$groupOneLine = if ($GroupName) { "<crs:Group><rdf:Alt><rdf:li xml:lang=`"x-default`">$groupText</rdf:li></rdf:Alt></crs:Group>" } else { "" }

# Cek apakah sudah ada versi satu-baris yang sama
$hasNameAltInline  = ($xmp -match [regex]::Escape($nameOneLine))
$hasGroupAltInline = ($GroupName -and ($xmp -match [regex]::Escape($groupOneLine)))

# Untuk mencegah duplikasi: hanya tambahkan yang belum ada
$partsToInsert = @()
if (-not $hasNameAltInline)  { $partsToInsert += $nameOneLine }
if ($GroupName -and -not $hasGroupAltInline) { $partsToInsert += $groupOneLine }

if ($partsToInsert.Count -gt 0) {
  if ($xmp -match '</crs:ToneCurvePV2012Blue>') {
    # Sisipkan tepat setelah tag penutup ToneCurve Blue, urutan: Name lalu Group
    $xmp = [regex]::Replace(
      $xmp,
      '</crs:ToneCurvePV2012Blue>',
      '</crs:ToneCurvePV2012Blue> ' + ($partsToInsert -join ' '),
      1
    )
  } else {
    # Fallback kalau tag tidak ada: tempelkan di akhir blok crs:Preset/rdf:Description
    $tail = ($partsToInsert -join ' ')
    if ($xmp -match '(?s)<crs:Preset>\s*<rdf:Description[^>]*>') {
      $xmp = [regex]::Replace(
        $xmp,
        '(?s)(<crs:Preset>\s*<rdf:Description[^>]*>)(.*?)</rdf:Description>',
        ('$1$2 ' + $tail + '</rdf:Description>'),
        1
      )
    } else {
      $xmp = [regex]::Replace($xmp, '</rdf:Description>', ' ' + $tail + '</rdf:Description>', 1)
    }
  }
}
# === END INSERT ===


  # Save output
  Set-Content -LiteralPath $xmpOut -Value $xmp -Encoding UTF8
  Write-Host "OK: $xmpOut"
}

Write-Host "Done. XMP files are in $OutFolder"
