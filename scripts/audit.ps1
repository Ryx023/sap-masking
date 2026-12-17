# audit.ps1 — deterministic auditor for step 6 of the sap-masking skill.
#
# Usage:
#   powershell -File audit.ps1 -TargetDir <tgt> -SourceDir <src> -ConfigPath <mapping.json>
#
# Checks (see references/03_audit_checklist.md):
#   1. residual sensitive values (content) = 0
#   2. residual sensitive values (filenames/folders) = 0
#   3. UTF-8 no BOM valid for every text file
#   4. source untouched (marker check)
#   5. file-count parity
#   6. manifest contains no echoed sensitive value
# Exits non-zero if any check fails.

param(
  [Parameter(Mandatory=$true)][string]$TargetDir,
  [Parameter(Mandatory=$true)][string]$SourceDir,
  [Parameter(Mandatory=$true)][string]$ConfigPath
)

$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$ro  = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
$fail = 0

$cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
$exts = $cfg.extensions
$contentRules = $cfg.content

$textFiles = Get-ChildItem -LiteralPath $TargetDir -Recurse -File | Where-Object { $exts -contains $_.Extension.ToLowerInvariant() }
$all = ($textFiles | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName, $utf8) }) -join "`n"

# 1) content residuals
Write-Output "== 1) content residuals (expect 0) =="
foreach ($m in $contentRules) {
  $opts = if ($m.mode -eq 'regex') { $ro } else { [System.Text.RegularExpressions.RegexOptions]::None }
  $n = ([regex]::Matches($all, $m.pattern, $opts)).Count
  if ($n -gt 0) { $fail = 1 }
  Write-Output ("   {0,-40} = {1}" -f $m.pattern, $n)
}

# 2) filename / folder residuals
Write-Output "== 2) filename/folder residuals (expect 0) =="
$nameRules = @($cfg.filenames) + @($cfg.folders | ForEach-Object { [pscustomobject]@{ pattern = $_.from; replacement = $_.to; mode = 'literal' } })
$badName = Get-ChildItem -LiteralPath $TargetDir -Recurse | Where-Object {
  $n = $_.Name
  foreach ($m in $nameRules) {
    $opts = if ($m.mode -eq 'regex') { $ro } else { [System.Text.RegularExpressions.RegexOptions]::None }
    if ([regex]::IsMatch($n, $m.pattern, $opts)) { return $true }
  }
  return $false
}
if ($badName) { $fail = 1; $badName | ForEach-Object { Write-Output "   RESIDUAL: $($_.FullName)" } }
else { Write-Output "   none" }

# 3) UTF-8 no BOM
Write-Output "== 3) UTF-8 no BOM =="
$badUtf8 = 0
foreach ($f in $textFiles) {
  $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
  if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { $badUtf8++ }
  else { try { [void](New-Object System.Text.UTF8Encoding($false,$true)).GetString($bytes) } catch { $badUtf8++ } }
}
if ($badUtf8 -gt 0) { $fail = 1 }
Write-Output "   invalid/bom files = $badUtf8"

# 4) source untouched (marker: source dir still exists; count parity)
Write-Output "== 4) source untouched =="
$srcExists = Test-Path -LiteralPath $SourceDir
if (-not $srcExists) { $fail = 1 }
Write-Output "   source dir exists = $srcExists"

# 5) file-count parity (text mirrored, binaries skipped)
Write-Output "== 5) file-count parity =="
$srcCount = (Get-ChildItem -LiteralPath $SourceDir -Recurse -File).Count
$tgtCount = (Get-ChildItem -LiteralPath $TargetDir -Recurse -File | Where-Object { $_.Name -ne '_SKIPPED_BINARY.txt' }).Count
$parity = ($srcCount -eq $tgtCount)
if (-not $parity) { $fail = 1 }
Write-Output "   source=$srcCount target=$tgtCount parity=$parity"

# 6) manifest hygiene
Write-Output "== 6) manifest echoes no sensitive value =="
$readme = Join-Path $TargetDir '_DESENSITIZE_README.md'
if (Test-Path -LiteralPath $readme) {
  $rc = [System.IO.File]::ReadAllText($readme, $utf8)
  $echo = $false
  foreach ($m in $contentRules) {
    if ($m.mode -eq 'literal' -and $rc -match [regex]::Escape($m.pattern)) { $echo = $true; Write-Output "   ECHO: $($m.pattern)" }
  }
  if ($echo) { $fail = 1 } else { Write-Output "   clean" }
} else { Write-Output "   no README (skip)" }

Write-Output ""
Write-Output ("AUDIT RESULT: " + $(if ($fail -eq 0) { 'PASS' } else { 'FAIL' }))
exit $fail
