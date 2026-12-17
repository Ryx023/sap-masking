# desensitize.ps1 — deterministic implementation of steps 2-4 of the
# sap-masking skill: scan source, map sensitive values to placeholders,
# transform content + filenames + folders into a target directory.
#
# Usage:
#   powershell -File desensitize.ps1 -SourceDir <src> -TargetDir <tgt> -ConfigPath <mapping.json>
#
# The source directory is never modified. Output is UTF-8 (no BOM). Binary files are
# mirrored (and recorded in _SKIPPED_BINARY.txt) but not content-transformed.
#
# mapping.json shape:
# {
#   "extensions": [".abap",".md",".wsdl",".xml",".txt",".json",".csv"],
#   "binary_extensions": [".docx",".xlsx",".png",".jpg",".gif"],
#   "content": [
#     { "pattern": "MY_RFC_DEST", "replacement": "<RFC_DEST>", "mode": "literal" },
#     { "pattern": "(?<=[_Z/])CODEA(?=[_./*]|$)", "replacement": "MOD1", "mode": "regex" }
#   ],
#   "filenames": [
#     { "pattern": "^MYNS_", "replacement": "Z", "mode": "regex" },
#     { "pattern": "P_MOD", "replacement": "P_GEN", "mode": "literal" }
#   ],
#   "folders": [ { "from": "Dev_MYNS", "to": "Dev_Z" } ]
# }

param(
  [Parameter(Mandatory=$true)][string]$SourceDir,
  [Parameter(Mandatory=$true)][string]$TargetDir,
  [Parameter(Mandatory=$true)][string]$ConfigPath
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$ro  = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase

$cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
$exts      = $cfg.extensions
$binExts   = $cfg.binary_extensions
$content   = $cfg.content
$filenames = $cfg.filenames
# Normalize folders ({from,to} -> {pattern,replacement}) so Map-Name treats them uniformly.
$folders   = @($cfg.folders | ForEach-Object {
  [pscustomobject]@{
    pattern     = $_.from
    replacement = $_.to
    mode        = if ($_.mode) { $_.mode } else { 'literal' }
  }
})

if (Test-Path -LiteralPath $TargetDir) { Remove-Item -LiteralPath $TargetDir -Recurse -Force }
New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null

$skipped = New-Object System.Collections.Generic.List[string]
$contentChanged = 0; $filesCopied = 0; $filesRenamed = 0; $foldersRenamed = 0

function Apply-Map([string]$text) {
  foreach ($m in $content) {
    $opts = if ($m.mode -eq 'regex') { $ro } else { [System.Text.RegularExpressions.RegexOptions]::None }
    $text = [regex]::Replace($text, $m.pattern, $m.replacement, $opts)
  }
  return $text
}

function Map-Name([string]$name, $rules) {
  foreach ($m in $rules) {
    $opts = if ($m.mode -eq 'regex') { $ro } else { [System.Text.RegularExpressions.RegexOptions]::None }
    $name = [regex]::Replace($name, $m.pattern, $m.replacement, $opts)
  }
  return $name
}

# Walk the source; compute a mapped relative path and write the transformed file.
$srcRoot = (Resolve-Path $SourceDir).Path
$srcFiles = Get-ChildItem -LiteralPath $srcRoot -Recurse -File

foreach ($sf in $srcFiles) {
  $rel = $sf.FullName.Substring($srcRoot.Length).TrimStart('\','/')
  $relParts = $rel -split '[\\/]'

  # Map folder names (non-leaf parts)
  $mappedDirs = New-Object System.Collections.Generic.List[string]
  for ($i=0; $i -lt $relParts.Count-1; $i++) {
    $dirName = Map-Name $relParts[$i] $folders
    $mappedDirs.Add($dirName)
  }
  $targetRel = (($mappedDirs -join '\') + '\' + (Map-Name $relParts[-1] $filenames)).TrimStart('\')
  $target = Join-Path $TargetDir $targetRel

  $dir = Split-Path $target -Parent
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }

  $ext = [System.IO.Path]::GetExtension($sf.Name).ToLowerInvariant()
  if ($binExts -contains $ext) {
    Copy-Item -LiteralPath $sf.FullName -Destination $target
    $skipped.Add($rel)
  } else {
    $text = [System.IO.File]::ReadAllText($sf.FullName, $utf8)
    $mapped = Apply-Map $text
    if ($mapped -ne $text) { $contentChanged++ }
    [System.IO.File]::WriteAllText($target, $mapped, $utf8)
  }
  $filesCopied++
  if ($relParts[-1] -ne (Split-Path $targetRel -Leaf)) { $filesRenamed++ }
}

# Folder renames count (folders whose final name differs from source name)
$srcDirs = Get-ChildItem -LiteralPath $srcRoot -Recurse -Directory
foreach ($sd in $srcDirs) {
  $srcName = $sd.Name
  $mappedName = Map-Name $srcName $folders
  if ($mappedName -ne $srcName) { $foldersRenamed++ }
}

[System.IO.File]::WriteAllLines((Join-Path $TargetDir '_SKIPPED_BINARY.txt'), $skipped, $utf8)

"files copied        : $filesCopied"
"content transformed : $contentChanged"
"files renamed       : $filesRenamed"
"folders renamed     : $foldersRenamed"
"binary skipped      : $($skipped.Count)"
