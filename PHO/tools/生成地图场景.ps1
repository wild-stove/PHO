# Level-0 scene emitter: writes res://maps/*.tscn from the SAME coordinate data
# that the ASCII map art uses. One source -> art and scenes cannot drift.
# NOTE: keep this file ASCII-only (Windows PowerShell 5.1 reads BOM-less .ps1 as ANSI).
# Usage: & .\PHO\tools\生成地图场景.ps1

$OUT = "E:\2D RPG\PHOrpg\maps"

# id | file | root | w | h | default spawn | scenery recipe | plats | doors | spawns | battles | saves
# plats:   cx,cy,w,h
# doors:   name,cx,cy,targetMap,targetSpawn      (empty target = inert, waits for its map)
# spawns:  name,x,y
# battles: name,cx,cy,w,h,npcResName            (res://data/npc/<npc>.tres)
# saves:   name,cx,cy,w,h
$M = @(
  @{ id='lv0_root'; file='tree_root.tscn'; root='TreeRoot'; w=2400; h=720; def='start'; rec='WHOLE_TREE'
     plats=@('1200,440,2400,80')
     doors=@('Up,2260,380,lv0_trunk_low,from_root')
     spawns=@('start,160,382','from_trunk_low,2180,382')
     battles=@('IntFaceBattle,1600,382,80,140,int_face')
     saves=@('SaveBeforeIntFace,1250,382,60,130') },
  @{ id='lv0_trunk_low'; file='trunk_low.tscn'; root='TrunkLow'; w=720; h=1440; def='from_root'; rec='TRUNK'
     plats=@('250,1360,500,40','470,1160,500,40','250,960,500,40','560,760,320,40','100,760,200,40','250,560,500,40','470,380,500,40')
     doors=@('Down,250,1320,lv0_root,from_trunk_low','Up,470,340,lv0_lower,from_trunk_low','Branch,80,720,lv0_twig_matrix,from_trunk_low')
     spawns=@('from_root,170,1338','from_lower,390,358','from_branch,160,738','from_twig_matrix,160,738') },
  @{ id='lv0_lower'; file='tree_lower.tscn'; root='TreeLower'; w=900; h=2160; def='from_root'; rec='CANOPY_SPARSE'
     plats=@('280,2080,460,40','620,1860,440,40','240,1640,420,40','600,1420,440,40','260,1200,420,40','760,1200,200,40','620,980,440,40','260,760,420,40','600,540,440,40','300,320,460,40')
     doors=@('Down,280,2040,lv0_trunk_low,from_lower','Up,300,280,lv0_trunk_mid,from_lower','Branch,820,1160,lv0_twig_grad,from_lower')
     spawns=@('from_trunk_low,200,2058','from_trunk_mid,220,298','from_twig_grad,700,1178')
     battles=@('BattleA,240,1580,80,140,lim','BattleB,620,890,80,140,i')
     saves=@('SaveMid,260,1110,60,130') },
  @{ id='lv0_trunk_mid'; file='trunk_mid.tscn'; root='TrunkMid'; w=720; h=1800; def='from_root'; rec='TRUNK'
     plats=@('470,1720,500,40','250,1520,500,40','470,1320,500,40','250,1120,500,40','470,920,500,40','250,720,500,40','470,520,500,40','250,320,500,40')
     doors=@('Down,250,1480,lv0_lower,from_trunk_mid','Up,470,280,lv0_mid,from_trunk_mid')
     spawns=@('from_lower,330,1498','from_mid,390,298') },
  @{ id='lv0_mid'; file='mid.tscn'; root='Mid'; w=900; h=2520; def='from_root'; rec='CANOPY_DENSE'
     plats=@('260,2440,440,40','620,2220,440,40','240,2000,420,40','600,1780,440,40','260,1560,420,40','620,1340,440,40','160,1340,200,40','260,1120,420,40','600,900,440,40','260,680,420,40','580,460,460,40','280,260,380,40')
     doors=@('Down,620,2180,lv0_trunk_mid,from_mid','Up,260,220,lv0_trunk_high,from_mid','Branch,80,1300,lv0_twig_epsdelta,from_mid')
     spawns=@('from_trunk_mid,540,2198','from_trunk_high,340,238','from_twig_epsdelta,220,1318')
     battles=@('BattleA,620,1270,80,140,lim','BattleB,300,1900,80,140,i')
     saves=@('SaveMid,440,1300,60,130') },
  @{ id='lv0_trunk_high'; file='trunk_high.tscn'; root='TrunkHigh'; w=720; h=2160; def='from_root'; rec='TRUNK'
     plats=@('250,2060,500,40','470,1860,500,40','250,1660,500,40','470,1460,500,40','250,1260,500,40','470,1060,500,40','250,860,500,40','470,660,500,40','250,460,500,40','470,260,500,40')
     doors=@('Down,470,1820,lv0_mid,from_trunk_high','Up,360,220,lv0_upper,from_trunk_high','Branch,620,1020,lv0_twig_contour,from_trunk_high')
     spawns=@('from_mid,390,1838','from_upper,280,238','from_twig_contour,540,1038') },
  @{ id='lv0_upper'; file='upper.tscn'; root='Upper'; w=1600; h=1440; def='from_root'; rec='CANOPY_SYMBOLS'
     plats=@('240,1300,320,40','560,1120,320,40','900,940,320,40','1220,800,320,40','900,620,320,40','560,460,320,40','800,300,400,40')
     doors=@('Down,240,1260,lv0_trunk_high,from_upper','Exit,800,190,,,140')
     spawns=@('from_trunk_high,160,1278')
     battles=@('BattleFinal,1220,760,80,140,int_face')
     saves=@('SaveUpper,900,860,60,130') },
  @{ id='lv0_twig_matrix'; file='twig_matrix.tscn'; root='TwigMatrix'; w=1400; h=720; def='from_trunk'; rec='BRANCH'
     plats=@('700,440,1400,80')
     doors=@('Back,120,380,lv0_trunk_low,from_twig_matrix','End,1280,380,lv0_branch_matrix,from_twig_matrix')
     spawns=@('from_trunk_low,200,382','from_branch,1200,382') },
  @{ id='lv0_twig_grad'; file='twig_grad.tscn'; root='TwigGrad'; w=1400; h=720; def='from_trunk'; rec='BRANCH'
     plats=@('700,440,1400,80')
     doors=@('Back,120,380,lv0_lower,from_twig_grad','End,1280,380,lv0_branch_grad,from_twig_grad')
     spawns=@('from_lower,200,382','from_branch,1200,382') },
  @{ id='lv0_twig_epsdelta'; file='twig_epsdelta.tscn'; root='TwigEpsDelta'; w=1400; h=720; def='from_trunk'; rec='BRANCH'
     plats=@('700,440,1400,80')
     doors=@('Back,120,380,lv0_mid,from_twig_epsdelta','End,1280,380,lv0_branch_epsdelta,from_twig_epsdelta')
     spawns=@('from_mid,200,382','from_branch,1200,382') },
  @{ id='lv0_twig_contour'; file='twig_contour.tscn'; root='TwigContour'; w=1400; h=720; def='from_trunk'; rec='BRANCH'
     plats=@('700,440,1400,80')
     doors=@('Back,120,380,lv0_trunk_high,from_twig_contour','End,1280,380,lv0_branch_contour,from_twig_contour')
     spawns=@('from_trunk_high,200,382','from_branch,1200,382') },
  @{ id='lv0_branch_matrix'; file='branch_matrix.tscn'; root='BranchMatrix'; w=900; h=720; def='from_twig'; rec='BRANCH_END'
     plats=@('450,440,900,80')
     doors=@('Back,140,380,lv0_twig_matrix,from_branch')
     spawns=@('from_twig_matrix,220,382')
     battles=@('Battle,640,382,80,140,lim')
     saves=@('Save,400,382,60,130') },
  @{ id='lv0_branch_grad'; file='branch_grad.tscn'; root='BranchGrad'; w=900; h=720; def='from_twig'; rec='BRANCH_END'
     plats=@('450,440,900,80')
     doors=@('Back,140,380,lv0_twig_grad,from_branch')
     spawns=@('from_twig_grad,220,382')
     battles=@('Battle,640,382,80,140,i')
     saves=@('Save,400,382,60,130') },
  @{ id='lv0_branch_epsdelta'; file='branch_epsdelta.tscn'; root='BranchEpsDelta'; w=900; h=720; def='from_twig'; rec='BRANCH_END'
     plats=@('450,440,900,80')
     doors=@('Back,140,380,lv0_twig_epsdelta,from_branch')
     spawns=@('from_twig_epsdelta,220,382')
     battles=@('Battle,640,382,80,140,int_face')
     saves=@('Save,400,382,60,130') },
  @{ id='lv0_branch_contour'; file='branch_contour.tscn'; root='BranchContour'; w=900; h=720; def='from_twig'; rec='BRANCH_END'
     plats=@('450,440,900,80')
     doors=@('Back,140,380,lv0_twig_contour,from_branch')
     spawns=@('from_twig_contour,220,382')
     battles=@('Battle,640,382,80,140,lim')
     saves=@('Save,400,382,60,130') }
)

$RECIPE = @{ WHOLE_TREE=0; TRUNK=1; CANOPY_SPARSE=2; CANOPY_DENSE=3; CANOPY_SYMBOLS=4; BRANCH=5; BRANCH_END=6 }

function Emit-Scene($m) {
  $L = New-Object System.Collections.Generic.List[string]
  $ext = New-Object System.Collections.Generic.List[string]
  $ext.Add('[ext_resource type="Script" path="res://overworld/map_root.gd" id="1_root"]')
  $ext.Add('[ext_resource type="Script" path="res://overworld/static_rect.gd" id="2_rect"]')
  if ($m.doors.Count -gt 0) { $ext.Add('[ext_resource type="Script" path="res://overworld/portal.gd" id="3_portal"]') }
  $ext.Add('[ext_resource type="Script" path="res://overworld/scenery.gd" id="4_scen"]')
  if ($m.ContainsKey('battles') -and $m.battles.Count -gt 0) { $ext.Add('[ext_resource type="Script" path="res://battle/battle_trigger.gd" id="5_battle"]') }
  if ($m.ContainsKey('saves') -and $m.saves.Count -gt 0) { $ext.Add('[ext_resource type="Script" path="res://overworld/save_point.gd" id="6_save"]') }
  $npcIds = @{}
  if ($m.ContainsKey('battles')) {
    $k = 0
    foreach ($b in $m.battles) {
      $p = $b -split ','
      if ($p.Count -ge 6 -and -not $npcIds.ContainsKey($p[5])) {
        $npcIds[$p[5]] = ('7_npc' + $k)
        $ext.Add('[ext_resource type="Resource" path="res://data/npc/' + $p[5] + '.tres" id="7_npc' + $k + '"]')
        $k++
      }
    }
  }
  $L.Add('[gd_scene load_steps=' + ($ext.Count + 1) + ' format=3]')
  $L.Add('')
  foreach ($e in $ext) { $L.Add($e) }
  $L.Add('')
  $L.Add('[node name="' + $m.root + '" type="Node2D"]')
  $L.Add('script = ExtResource("1_root")')
  $L.Add('map_id = "' + $m.id + '"')
  $L.Add('default_spawn = "' + $m.def + '"')
  # platforms
  $i = 1
  foreach ($p in $m.plats) {
    $v = $p -split ','
    $L.Add('')
    $L.Add('[node name="P' + $i + '" type="Node2D" parent="."]')
    $L.Add('position = Vector2(' + $v[0] + ', ' + $v[1] + ')')
    $L.Add('script = ExtResource("2_rect")')
    $L.Add('size = Vector2(' + $v[2] + ', ' + $v[3] + ')')
    $i++
  }
  # doors
  foreach ($d in $m.doors) {
    $v = $d -split ','
    $L.Add('')
    $L.Add('[node name="' + $v[0] + '" type="Node2D" parent="."]')
    $L.Add('position = Vector2(' + $v[1] + ', ' + $v[2] + ')')
    $L.Add('script = ExtResource("3_portal")')
    $dw = 80
    $dh = 80
    if ($v.Count -ge 6 -and $v[5] -ne '') { $dw = [int]$v[5]; $dh = [int]$v[5] }
    $L.Add('size = Vector2(' + $dw + ', ' + $dh + ')')
    if ($v[3] -ne '') {
      $L.Add('target_map = "' + $v[3] + '"')
      $L.Add('target_spawn = "' + $v[4] + '"')
    }
  }
  # spawn markers
  foreach ($s in $m.spawns) {
    $v = $s -split ','
    $L.Add('')
    $L.Add('[node name="' + $v[0] + '" type="Marker2D" parent="."]')
    $L.Add('position = Vector2(' + $v[1] + ', ' + $v[2] + ')')
  }
  # battles
  if ($m.ContainsKey('battles')) {
    foreach ($b in $m.battles) {
      $v = $b -split ','
      $L.Add('')
      $L.Add('[node name="' + $v[0] + '" type="Node2D" parent="."]')
      $L.Add('position = Vector2(' + $v[1] + ', ' + $v[2] + ')')
      $L.Add('script = ExtResource("5_battle")')
      $L.Add('definition = ExtResource("' + $npcIds[$v[5]] + '")')
      # height is forced to TRIGGER_H: an 80x140 box can be jumped clean over
      # (jump apex puts the feet ~190 px up, well above a 140 px box).
      $L.Add('size = Vector2(' + $v[3] + ', ' + 700 + ')')
    }
  }
  # saves
  if ($m.ContainsKey('saves')) {
    foreach ($s in $m.saves) {
      $v = $s -split ','
      $L.Add('')
      $L.Add('[node name="' + $v[0] + '" type="Node2D" parent="."]')
      $L.Add('position = Vector2(' + $v[1] + ', ' + $v[2] + ')')
      $L.Add('script = ExtResource("6_save")')
      $L.Add('size = Vector2(' + $v[3] + ', ' + 700 + ')')
    }
  }
  # near scenery: rebuild() centres it horizontally on the node and puts its LAST row on it.
  # Baseline: recipes that draw a tree standing on ground (WHOLE_TREE / BRANCH / BRANCH_END)
  # must sit on the PLATFORM TOP, not on the map's bottom edge -- otherwise the roots end up
  # buried under the floor. Trunk/canopy recipes fill the whole map, so they use the bottom.
  $gc = [int]($m.w / 12)
  $gr = [int]($m.h / 18)
  $base = $m.h
  if ($m.rec -eq 'WHOLE_TREE' -or $m.rec -eq 'BRANCH' -or $m.rec -eq 'BRANCH_END') {
    $top = [double]::MaxValue
    foreach ($p in $m.plats) {
      $v = $p -split ','
      $t = [double]$v[1] - [double]$v[3] / 2.0
      if ($t -lt $top) { $top = $t }
    }
    if ($top -ne [double]::MaxValue) { $base = $top }
  }
  $L.Add('')
  $L.Add('[node name="Scenery" type="Node2D" parent="."]')
  $L.Add('position = Vector2(' + ($m.w / 2) + ', ' + $base + ')')
  $L.Add('script = ExtResource("4_scen")')
  $L.Add('recipe = ' + $RECIPE[$m.rec])
  $L.Add('grid_cols = ' + $gc)
  $L.Add('grid_rows = ' + $gr)
  $L.Add('cell_size = Vector2(12, 18)')
  $L.Add('')
  return ($L -join "`n")
}

$made = @()
foreach ($m in $M) {
  $path = Join-Path $OUT $m.file
  $txt = Emit-Scene $m
  [System.IO.File]::WriteAllText($path, $txt, (New-Object System.Text.UTF8Encoding $false))
  $made += $m.file
}

# registry
$rl = New-Object System.Collections.Generic.List[string]
$rl.Add('[gd_resource type="Resource" script_class="MapRegistry" load_steps=2 format=3]')
$rl.Add('')
$rl.Add('[ext_resource type="Script" path="res://overworld/map_registry.gd" id="1_mapreg"]')
$rl.Add('')
$rl.Add('[resource]')
$rl.Add('script = ExtResource("1_mapreg")')
# ---------------------------------------------------------------------------
# map_registry.tres is NOT emitted here on purpose.
#
# Two attempts to emit it from $M both produced a file with a SINGLE entry, which reads
# as "every map is unregistered" -- and because this script overwrites the file each run,
# it also silently clobbered a hand-written registry twice. Not worth the risk:
# the registry is maintained by hand at res://data/map_registry.tres.
#
# If a new map is added here, add its entry there too.
# ---------------------------------------------------------------------------

Write-Output ("scenes written: " + $made.Count)
foreach ($f in $made) { Write-Output ("  " + $f) }
