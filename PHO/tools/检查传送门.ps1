# Verify every portal's target_map / target_spawn actually resolves.
# Usage: & .\PHO\tools\检查传送门.ps1     (exit 0 = all good)
#
# Why this exists: door targets are hand-ish data spread over 15 scenes.
# A wrong spawn name fails silently at runtime -- goto() does NOT error on it,
# the player just lands somewhere (possibly on the return door, and gets bounced back).
#
# Two real bugs this caught:
#   upper.Exit had target_map = "140" (a stray size field in the data row),
#   and 8 twig/branch doors pointed at spawn names that did not exist in the target map.
#
# NOTE: keep ASCII-only content (PowerShell 5.1 reads BOM-less .ps1 as ANSI).

$ErrorActionPreference = 'Stop'
Set-Location 'E:\2D RPG'
$scenes = Get-ChildItem 'PHOrpg\maps\*.tscn'

# map_id -> available Marker2D spawn names
$byId = @{}
foreach ($f in $scenes) {
  $txt = [System.IO.File]::ReadAllText($f.FullName)
  $id = ''
  if ($txt -match 'map_id = "([^"]+)"') { $id = $Matches[1] }
  $sp = @()
  foreach ($m in [regex]::Matches($txt, '\[node name="([^"]+)" type="Marker2D"')) { $sp += $m.Groups[1].Value }
  $byId[$id] = @($sp)
}

$bad = 0; $tot = 0
foreach ($f in $scenes) {
  $txt = [System.IO.File]::ReadAllText($f.FullName)
  # walk node blocks that are direct children; a portal block carries target_map
  foreach ($m in [regex]::Matches($txt, '(?s)\[node name="([^"]+)" type="Node2D" parent="\."\](.*?)(?=\[node |\z)')) {
    $nm = $m.Groups[1].Value
    $body = $m.Groups[2].Value
    if ($body -notmatch 'target_map = "([^"]*)"') { continue }
    $tm = $Matches[1]
    $ts = ''
    if ($body -match 'target_spawn = "([^"]*)"') { $ts = $Matches[1] }
    $tot++
    if (-not $byId.ContainsKey($tm)) {
      $bad++
      Write-Output ("BAD  no such map    " + $f.BaseName + " :: " + $nm + " -> " + $tm)
      continue
    }
    if ($ts -ne '' -and -not ($byId[$tm] -contains $ts)) {
      $bad++
      Write-Output ("BAD  no such spawn  " + $f.BaseName + " :: " + $nm + " -> " + $tm + "/'" + $ts + "'   (has: " + ($byId[$tm] -join ',') + ")")
    }
  }
}
Write-Output ("--- portals with a target: " + $tot + "   broken: " + $bad + " ---")
if ($bad -gt 0) { exit 1 }
