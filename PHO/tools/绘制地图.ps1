# Level-0 map ASCII renderer.
# Usage: & .\PHO\tools\绘制地图.ps1   (file name is Chinese, content is ASCII on purpose:
#        Windows PowerShell 5.1 reads BOM-less .ps1 as ANSI, so non-ASCII comments
#        get mangled and can swallow the next line.)
# Scale: 1 cell = 24 px wide x 48 px tall (2:1, so the picture is not stretched).
# Legend: # ground/platform  ^ up-door  v down-door  < > branch-door  X exit
#         @ start  o arrival  S save point  ! battle trigger  * cutscene/interact  N story NPC

$SX = 24
$SY = 48

$MAPS = @(
  @{ id='lv0_root'; w=2400; h=720
     rects=@('1200,440,2400,80,#','2260,340,80,80,^')
     marks=@('160,382,@','900,382,N','1250,382,S','1600,382,!','2180,382,o') },

  @{ id='lv0_trunk_low'; w=720; h=1440
     rects=@('200,1360,400,40,#','420,1160,400,40,#','200,960,400,40,#','440,760,480,40,#','100,760,200,40,#','200,560,400,40,#','420,380,400,40,#',
             '200,1320,80,80,v','460,340,80,80,^','80,720,80,80,<')
     marks=@('120,1338,o','380,358,o','180,738,o') },

  @{ id='lv0_lower'; w=900; h=2160
     rects=@('280,2080,460,40,#','620,1860,420,40,#','240,1640,420,40,#','600,1420,440,40,#','260,1200,420,40,#','760,1200,200,40,#','620,980,440,40,#','260,760,420,40,#','600,540,440,40,#','300,320,460,40,#',
             '280,2040,80,80,v','300,280,80,80,^','820,1160,80,80,>')
     marks=@('200,2058,o','220,298,o','700,1178,o','240,1580,!','260,1110,S','620,890,!') },

  @{ id='lv0_trunk_mid'; w=720; h=1800
     rects=@('500,1720,400,40,#','180,1520,360,40,#','500,1320,400,40,#','180,1120,380,40,#','500,920,400,40,#','180,720,380,40,#','500,520,400,40,#','200,320,420,40,#',
             '180,1480,80,80,v','200,280,80,80,^')
     marks=@('280,1498,o','300,298,o') },

  @{ id='lv0_mid'; w=900; h=2520
     rects=@('260,2440,440,40,#','620,2220,440,40,#','240,2000,420,40,#','600,1780,440,40,#','260,1560,420,40,#','620,1340,440,40,#','160,1340,200,40,#','260,1120,420,40,#','600,900,440,40,#','260,680,420,40,#','580,460,460,40,#','280,260,380,40,#',
             '620,2180,80,80,v','260,220,80,80,^','80,1300,80,80,<')
     marks=@('540,2198,o','340,238,o','220,1318,o','620,1270,*') },

  @{ id='lv0_trunk_high'; w=720; h=2160
     rects=@('200,2060,400,40,#','500,1860,400,40,#','180,1660,380,40,#','500,1460,400,40,#','180,1260,380,40,#','500,1060,400,40,#','180,860,380,40,#','500,660,400,40,#','200,460,400,40,#','360,260,420,40,#',
             '500,1820,80,80,v','360,220,80,80,^','620,1020,80,80,>')
     marks=@('600,1838,o','280,238,o','540,1038,o') },

  @{ id='lv0_upper'; w=1600; h=1440
     rects=@('240,1300,320,40,#','560,1120,320,40,#','900,940,320,40,#','1220,800,320,40,#','900,620,320,40,#','560,460,320,40,#','800,300,400,40,#',
             '240,1260,80,80,v','800,190,140,140,X')
     marks=@('160,1278,o','1220,760,!','900,860,S','800,220,*') },

  @{ id='lv0_twig_matrix'; w=1400; h=720
     rects=@('700,440,1400,80,#','120,340,80,80,<','1280,340,80,80,>')
     marks=@('200,382,o','1200,382,o') },
  @{ id='lv0_twig_grad'; w=1400; h=720
     rects=@('700,440,1400,80,#','120,340,80,80,<','1280,340,80,80,>')
     marks=@('200,382,o','1200,382,o') },
  @{ id='lv0_twig_epsdelta'; w=1400; h=720
     rects=@('700,440,1400,80,#','120,340,80,80,<','1280,340,80,80,>')
     marks=@('200,382,o','1200,382,o') },
  @{ id='lv0_twig_contour'; w=1400; h=720
     rects=@('700,440,1400,80,#','120,340,80,80,<','1280,340,80,80,>')
     marks=@('200,382,o','1200,382,o') },

  @{ id='lv0_branch_matrix'; w=900; h=720
     rects=@('450,440,900,80,#','140,340,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') },
  @{ id='lv0_branch_grad'; w=900; h=720
     rects=@('450,440,900,80,#','140,340,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') },
  @{ id='lv0_branch_epsdelta'; w=900; h=720
     rects=@('450,440,900,80,#','140,340,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') },
  @{ id='lv0_branch_contour'; w=900; h=720
     rects=@('450,440,900,80,#','140,340,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') }
)

# World tree: global vertical axis. Each map declares which band of it it shows.
$TREE_H = 12800
$BANDS = @(
  @{ id='lv0_upper';      y0=560;   y1=2000  },
  @{ id='lv0_trunk_high'; y0=2000;  y1=4160  },
  @{ id='lv0_mid';        y0=4160;  y1=6680  },
  @{ id='lv0_trunk_mid';  y0=6680;  y1=8480  },
  @{ id='lv0_lower';      y0=8480;  y1=10640 },
  @{ id='lv0_trunk_low';  y0=10640; y1=12080 },
  @{ id='lv0_root';       y0=12080; y1=12800 }
)

Write-Output ("=== WORLD TREE  0-" + $TREE_H + " px  (1 row = 400 px, 1 col = 80 px) ===")
$shown = -1
for ($row = 0; $row -lt [int][math]::Ceiling($TREE_H / 400); $row++) {
  $y = $row * 400
  $band = $null
  foreach ($b in $BANDS) { if ($y -ge $b.y0 -and $y -lt $b.y1) { $band = $b } }
  $chars = ('                              ').ToCharArray()
  if ($null -eq $band) {
    for ($c = 7; $c -le 22; $c++) { if ((($c + $row) % 4) -lt 2) { $chars[$c] = '~' } }
  } else {
    $w = 2
    if ($band.id -eq 'lv0_trunk_low') { $w = 4 }
    if ($band.id -eq 'lv0_root') { $w = 7 }
    for ($c = (15 - $w); $c -le (14 + $w); $c++) { $chars[$c] = '|' }
  }
  $label = ''
  if (($null -ne $band) -and ($band.y0 -ne $shown)) {
    $label = '  <- ' + $band.id + '  ' + $band.y0 + '-' + $band.y1
    $shown = $band.y0
  }
  Write-Output (('{0,6} ' -f $y) + (-join $chars) + $label)
}
Write-Output ''

foreach ($m in $MAPS) {
  $cols = [int][math]::Ceiling($m.w / $SX)
  $rows = [int][math]::Ceiling($m.h / $SY)
  $g = New-Object 'char[,]' $rows, $cols
  for ($r = 0; $r -lt $rows; $r++) { for ($c = 0; $c -lt $cols; $c++) { $g[$r, $c] = ' ' } }

  foreach ($rc in $m.rects) {
    $p = $rc -split ','
    $cx = [double]$p[0]; $cy = [double]$p[1]; $rw = [double]$p[2]; $rh = [double]$p[3]; $sym = $p[4]
    $x0 = [int][math]::Floor(($cx - $rw / 2) / $SX)
    $x1 = [int][math]::Ceiling(($cx + $rw / 2) / $SX) - 1
    $y0 = [int][math]::Floor(($cy - $rh / 2) / $SY)
    $y1 = [int][math]::Ceiling(($cy + $rh / 2) / $SY) - 1
    for ($r = [math]::Max($y0, 0); $r -le [math]::Min($y1, $rows - 1); $r++) {
      for ($c = [math]::Max($x0, 0); $c -le [math]::Min($x1, $cols - 1); $c++) { $g[$r, $c] = $sym }
    }
  }
  foreach ($mk in $m.marks) {
    $p = $mk -split ','
    $c = [int][math]::Floor([double]$p[0] / $SX)
    $r = [int][math]::Floor([double]$p[1] / $SY)
    if ($r -ge 0 -and $r -lt $rows -and $c -ge 0 -and $c -lt $cols) { $g[$r, $c] = $p[2] }
  }

  $bandTxt = ''
  foreach ($b in $BANDS) { if ($b.id -eq $m.id) { $bandTxt = '  [tree ' + $b.y0 + '-' + $b.y1 + ']' } }
  Write-Output ("=== " + $m.id + "  " + $m.w + "x" + $m.h + "  (" + $cols + "x" + $rows + " cells, 1 cell = " + $SX + "x" + $SY + " px)" + $bandTxt + " ===")
  $ruler = '     '
  for ($c = 0; $c -lt $cols; $c += 8) { $ruler += ('|' + ('' + ($c * $SX)).PadRight(7)) }
  Write-Output $ruler
  for ($r = 0; $r -lt $rows; $r++) {
    $line = ''
    for ($c = 0; $c -lt $cols; $c++) { $line += $g[$r, $c] }
    Write-Output (('{0,4} ' -f ($r * $SY)) + $line)
  }
  Write-Output ''
}
