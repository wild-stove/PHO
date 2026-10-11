# Level-0 map ASCII renderer (functional + near-scenery layers).
# Usage: & .\PHO\tools\绘制地图.ps1
# NOTE: keep this file ASCII-only. Windows PowerShell 5.1 reads BOM-less .ps1 as ANSI;
#       non-ASCII comments get mangled and can swallow the next line (already bit us once).
# Scale: 1 cell = 24 x 48 px (2:1).
# Legend (far layer): ~ canopy   | trunk
# Legend (near layer): t trunk block   r root mass   . foliage   + big floating symbol   = branch
# Legend (functional): # ground/platform  ^ v up/down door  < > branch door  X exit
#                      @ start  o arrival  S save point  ! battle trigger  * cutscene  N story NPC
#
# COORDINATE RULES (corrected against the drawing -- see 地图字符画.md):
#   * door centre y = platform top - 20   (so a standing body, top-36..top, overlaps the door)
#   * door 80x80; arrival ~80 px away and OUTSIDE the door box (40 + player half 7 = 47 < 80)
#   * trunk segments: adjacent platforms overlap >= 180 px (they are pacing, not challenge)
#   * canopy maps may overlap less (that is where "find your own path" starts)

$SX = 24
$SY = 48

$MAPS = @(
  @{ id='lv0_root'; w=2400; h=720
     near=@('1200,200,200,400,t','1200,450,760,140,r','500,330,240,90,.')
     rects=@('1200,440,2400,80,#','2260,380,80,80,^')
     marks=@('160,382,@','900,382,N','1250,382,S','1600,382,!','2180,382,o') },

  @{ id='lv0_trunk_low'; w=720; h=1440
     near=@('150,720,300,1440,t','580,720,240,1440,t','360,300,80,300,.')
     rects=@('250,1360,500,40,#','470,1160,500,40,#','250,960,500,40,#','470,760,500,40,#','140,760,320,40,#','250,560,500,40,#','470,380,500,40,#',
             '250,1320,80,80,v','470,340,80,80,^','80,720,80,80,<')
     marks=@('170,1338,o','390,358,o','240,738,o') },

  @{ id='lv0_lower'; w=900; h=2160
     near=@('250,480,420,200,.','680,1180,380,200,.','300,1820,400,200,.','600,700,90,90,+','180,1450,80,80,+')
     rects=@('280,2080,460,40,#','620,1860,440,40,#','240,1640,420,40,#','600,1420,440,40,#','260,1200,420,40,#','760,1200,200,40,#','620,980,440,40,#','260,760,420,40,#','600,540,440,40,#','300,320,460,40,#',
             '280,2040,80,80,v','300,280,80,80,^','820,1160,80,80,>')
     marks=@('200,2058,o','220,298,o','700,1178,o','240,1580,!','260,1110,S','620,890,!') },

  @{ id='lv0_trunk_mid'; w=720; h=1800
     near=@('110,900,280,1800,t','600,900,240,1800,t','350,400,90,260,.')
     rects=@('470,1720,500,40,#','250,1520,500,40,#','470,1320,500,40,#','250,1120,500,40,#','470,920,500,40,#','250,720,500,40,#','470,520,500,40,#','250,320,500,40,#',
             '250,1480,80,80,v','470,280,80,80,^')
     marks=@('330,1498,o','390,298,o') },

  @{ id='lv0_mid'; w=900; h=2520
     near=@('250,400,440,220,.','650,900,420,220,.','260,1400,440,220,.','640,1900,440,220,.','300,2350,420,200,.',
            '700,300,140,140,+','220,800,160,160,+','720,1500,170,170,+','240,2100,150,150,+','600,2350,130,130,+')
     rects=@('260,2440,440,40,#','620,2220,440,40,#','240,2000,420,40,#','600,1780,440,40,#','260,1560,420,40,#','620,1340,440,40,#','160,1340,200,40,#','260,1120,420,40,#','600,900,440,40,#','260,680,420,40,#','580,460,460,40,#','280,260,380,40,#',
             '620,2180,80,80,v','260,220,80,80,^','80,1300,80,80,<')
     marks=@('540,2198,o','340,238,o','220,1318,o','620,1270,*') },

  @{ id='lv0_trunk_high'; w=720; h=2160
     near=@('120,1080,260,2160,t','600,1080,220,2160,t','360,350,80,220,.')
     rects=@('250,2060,500,40,#','470,1860,500,40,#','250,1660,500,40,#','470,1460,500,40,#','250,1260,500,40,#','470,1060,500,40,#','250,860,500,40,#','470,660,500,40,#','250,460,500,40,#','470,260,500,40,#',
             '470,1820,80,80,v','360,220,80,80,^','620,1020,80,80,>')
     marks=@('390,1838,o','280,238,o','540,1038,o') },

  @{ id='lv0_upper'; w=1600; h=1440
     near=@('300,200,340,180,.','1250,180,320,160,.','800,760,300,150,.',
            '250,600,200,200,+','620,400,220,220,+','1050,1000,200,200,+','1400,650,190,190,+','750,1150,210,210,+')
     rects=@('240,1300,320,40,#','560,1120,320,40,#','900,940,320,40,#','1220,800,320,40,#','900,620,320,40,#','560,460,320,40,#','800,300,400,40,#',
             '240,1260,80,80,v','800,190,140,140,X')
     marks=@('160,1278,o','1220,760,!','900,860,S','800,220,*') },

  @{ id='lv0_twig_matrix'; w=1400; h=720
     near=@('700,180,1400,120,=','700,600,1400,180,.','150,520,300,150,.')
     rects=@('700,440,1400,80,#','120,380,80,80,<','1280,380,80,80,>')
     marks=@('200,382,o','1200,382,o') },
  @{ id='lv0_twig_grad'; w=1400; h=720
     near=@('700,180,1400,120,=','700,600,1400,180,.','150,520,300,150,.')
     rects=@('700,440,1400,80,#','120,380,80,80,<','1280,380,80,80,>')
     marks=@('200,382,o','1200,382,o') },
  @{ id='lv0_twig_epsdelta'; w=1400; h=720
     near=@('700,180,1400,120,=','700,600,1400,180,.','150,520,300,150,.','1250,520,320,150,.+')
     rects=@('700,440,1400,80,#','120,380,80,80,<','1280,380,80,80,>')
     marks=@('200,382,o','1200,382,o') },
  @{ id='lv0_twig_contour'; w=1400; h=720
     near=@('700,180,1400,120,=','700,600,1400,180,.','150,520,300,150,.','1250,520,320,150,+')
     rects=@('700,440,1400,80,#','120,380,80,80,<','1280,380,80,80,>')
     marks=@('200,382,o','1200,382,o') },

  @{ id='lv0_branch_matrix'; w=900; h=720
     near=@('450,180,900,140,.','160,560,420,200,.','760,560,380,200,.')
     rects=@('450,440,900,80,#','140,380,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') },
  @{ id='lv0_branch_grad'; w=900; h=720
     near=@('450,180,900,140,.','160,560,420,200,.','760,560,380,200,.')
     rects=@('450,440,900,80,#','140,380,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') },
  @{ id='lv0_branch_epsdelta'; w=900; h=720
     near=@('450,180,900,140,.','160,560,420,200,.','760,560,380,200,.','700,220,180,150,+')
     rects=@('450,440,900,80,#','140,380,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') },
  @{ id='lv0_branch_contour'; w=900; h=720
     near=@('450,180,900,140,.','160,560,420,200,.','760,560,380,200,.','700,220,180,150,+')
     rects=@('450,440,900,80,#','140,380,80,80,<')
     marks=@('220,382,o','640,382,!','400,382,S') }
)

# World tree: global vertical axis; each map declares which band it shows.
$TREE_H = 36000
$ROW_PX = 800
# Playable bands only. The tree is MUCH taller than these: the space between
# consecutive bands is "skipped distance" -- not playable, but the far layer
# slides across it so the player sees it go by.
$BANDS = @(
  @{ id='lv0_upper';      y0=1000;  y1=2440  },
  @{ id='lv0_trunk_high'; y0=5440;  y1=7600  },
  @{ id='lv0_mid';        y0=10600; y1=13120 },
  @{ id='lv0_trunk_mid';  y0=16120; y1=17920 },
  @{ id='lv0_lower';      y0=20920; y1=23080 },
  @{ id='lv0_trunk_low';  y0=26080; y1=27520 },
  @{ id='lv0_root';       y0=30520; y1=31240 }
)

Write-Output ("=== FAR LAYER / WORLD TREE  0-" + $TREE_H + " px  (1 row = " + $ROW_PX + " px) ===")
Write-Output "      [PLAY] = playable band.  The blank stretches between them are skipped distance:"
Write-Output "              the far layer slides across them on a map switch, so the player sees them."
Write-Output ""
$GAPS = @()
$sortedBands = $BANDS | Sort-Object y0
for ($i = 0; $i -lt $sortedBands.Count - 1; $i++) {
  $GAPS += @{ y0 = $sortedBands[$i].y1; y1 = $sortedBands[$i + 1].y0 }
}
$rows = [int][math]::Ceiling($TREE_H / $ROW_PX)
for ($row = 0; $row -lt $rows; $row++) {
  $y = $row * $ROW_PX
  $chars = ('                              ').ToCharArray()
  if ($y -lt 1000) {
    for ($c = 7; $c -le 22; $c++) { if ((($c + $row) % 4) -lt 2) { $chars[$c] = '~' } }
  } else {
    $w = 2
    if ($y -ge 26080) { $w = 4 }
    if ($y -ge 30520) { $w = 7 }
    for ($c = (15 - $w); $c -le (14 + $w); $c++) { $chars[$c] = '|' }
  }
  $note = ''
  foreach ($b in $BANDS) {
    if ($y -ge $b.y0 -and $y -lt $b.y1) {
      $note = '  [PLAY] ' + $b.id + '   ' + ($b.y1 - $b.y0) + ' px'
    }
  }
  foreach ($gp in $GAPS) {
    if ($y -ge $gp.y0 -and $y -lt $gp.y1 -and ($y - $gp.y0) -lt $ROW_PX) {
      $note = '  .... skipped ' + ($gp.y1 - $gp.y0) + ' px ....'
    }
  }
  Write-Output (('{0,6} ' -f $y) + (-join $chars) + $note)
}
Write-Output ''

foreach ($m in $MAPS) {
  $cols = [int][math]::Ceiling($m.w / $SX)
  $rows = [int][math]::Ceiling($m.h / $SY)
  $g = New-Object 'char[,]' $rows, $cols
  for ($r = 0; $r -lt $rows; $r++) { for ($c = 0; $c -lt $cols; $c++) { $g[$r, $c] = ' ' } }

  # draw a list of 'cx,cy,w,h,sym' rects
  function Paint($list) {
    foreach ($rc in $list) {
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
  }

  Paint $m.near
  Paint $m.rects

  foreach ($mk in $m.marks) {
    $p = $mk -split ','
    $c = [int][math]::Floor([double]$p[0] / $SX)
    $r = [int][math]::Floor([double]$p[1] / $SY)
    if ($r -ge 0 -and $r -lt $rows -and $c -ge 0 -and $c -lt $cols) { $g[$r, $c] = $p[2] }
  }

  $bandTxt = ''
  foreach ($b in $BANDS) { if ($b.id -eq $m.id) { $bandTxt = '  [tree ' + $b.y0 + '-' + $b.y1 + ']' } }
  Write-Output ("=== " + $m.id + "  " + $m.w + "x" + $m.h + "  (" + $cols + "x" + $rows + " cells)" + $bandTxt + " ===")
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
