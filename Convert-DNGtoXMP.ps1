# Convert-DNGtoXMP.ps1 — PS5 compatible (Final)
# Output: .\xmp\<GroupName> - <DNGName>.xmp
# Sets inside XMP:
#   crs:Name     = "GroupName - DNGName"
#   crs:SortName = "GroupName - DNGName"
#   crs:Cluster  = "GroupName"
#   crs:Group    = "GroupName" (rdf:Alt/rdf:li)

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

  # Sync crs:Group element (rdf:Alt/rdf:li) with GroupName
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
        ('$1' + $clusterEsc + '$3'), 1)
    } elseif ($xmp -match '(?s)<crs:Preset>\s*<rdf:Description[^>]*>') {
      $xmp = [regex]::Replace($xmp,
        '(?s)(<crs:Preset>\s*<rdf:Description[^>]*>)(.*?)</rdf:Description>',
        ('$1$2' + "`n" + $groupBlock + "`n</rdf:Description>"), 1)
    } else {
      $xmp = [regex]::Replace($xmp, '</rdf:Description>',
        "$groupBlock`n</rdf:Description>", 1)
    }
  }

  # Save output
  Set-Content -LiteralPath $xmpOut -Value $xmp -Encoding UTF8
  Write-Host "OK: $xmpOut"
}

Write-Host "Done. XMP files are in $OutFolder"
