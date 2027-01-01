class_name Lv1HubShopScenery
extends Node2D
## 第 1 关《惯性牢笼》质心前厅 · 前景地表与 3/4 暖光店面立面层（z_index = -5）。
## - 对标高工艺标准：
##   1) 完整 3/4 砖石店面立面：屋檐挑檐 + 双扇暖光格栅橱窗（暖黄灯光自然洒向石阶路面）+ 木质嵌板推门 + 石阶门槛；
##   2) 极简 SVG 木质长椅（art/bench_wood.svg）替代纯色矩形；
##   3) Brogue 4×2 混凝土地砖分块、锈斑、力学刻痕与离散阶跃暖光圈。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -12
const COL_MAX := 120
const ROW_MIN := 0
const ROW_MAX := 42

const C_CONCRETE_BG := Color("#262f40")
const C_CONCRETE_FG := Color("#4e5c78")
const C_WALK_BG := Color("#344057")
const C_WALK_FG := Color("#7d8eae")
const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_RUST_FG := Color("#b86342")
const C_WALL_TOP_BG := Color("#9e5a3c")
const C_WALL_TOP_FG := Color("#f0e6d2")
const C_WALL_FRONT_BG := Color("#522c22")
const C_WALL_FRONT_FG := Color("#c97e5c")
const C_WOOD_BG := Color("#6b4428")
const C_WOOD_FG := Color("#f0d399")
const C_WIN_BG := Color("#5c441e")
const C_WIN_FG := Color("#ffd678")
const C_WARM_GLOW := Color("#f5c25b")
const C_MECH_GLYPH := Color("#5f7396")

const MECH_GLYPHS := ["r", "m", "Σ", "·", "≡", "⊥", "F", "p"]

const DECK_RECTS := [
	Rect2(240.0, 252.0, 800.0, 288.0),   # 主前厅广场
	Rect2(-144.0, 324.0, 420.0, 144.0),  # 西入口引桥（延伸出界）
	Rect2(1004.0, 324.0, 420.0, 144.0),  # 东出口引桥（延伸出界）
	Rect2(576.0, 198.0, 128.0, 72.0),    # 北侧门店门廊
]

## 独立式「质心」商店建筑（参考 Undertale Snowdin/MTT 经典 3/4 立面比例）：
## - 建筑主体内收于广场北侧中央 x ∈ [396, 884]（左右各留出开放观景广场，不再贴满整条边像挡土墙）；
## - 屋顶：2 行厚（36px，y ∈ [144, 180]），左右各挑出墙体 12px 形成真实挑檐；
## - 竖直正面砖墙：4 行高（72px，y ∈ [180, 252]，约为主角身高的 2.4 倍），顶行带屋檐下重投影，底行带石质墙裙基座；
## - 橱窗与双开木门完全落在高挑的砖墙立面内部，门楣上方加挑出遮雨棚。
const SHOP_BODY := Rect2(396.0, 180.0, 488.0, 72.0)   # 4 行高正面砖墙
const SHOP_ROOF := Rect2(384.0, 144.0, 512.0, 36.0)   # 2 行厚挑檐屋顶（左右各挑出 12px）
const WALL_RECTS := [
	Rect2(396.0, 180.0, 180.0, 72.0),
	Rect2(704.0, 180.0, 180.0, 72.0),
]

## 店面两扇暖光格栅橱窗（居中嵌在 4 行高砖墙立面中段 y ∈ [198, 234]）
const WINDOW_RECTS := [
	Rect2(444.0, 198.0, 84.0, 36.0),
	Rect2(752.0, 198.0, 84.0, 36.0),
]

const LAMPS := [
	Vector2(510.0, 290.0),
	Vector2(770.0, 290.0),
	Vector2(640.0, 224.0),
	Vector2(438.0, 240.0),
	Vector2(846.0, 240.0),
]

var _fg_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _bench_tex: Texture2D = null

func _ready() -> void:
	z_index = -5
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	if ResourceLoader.exists("res://art/bench_wood.svg"):
		_bench_tex = load("res://art/bench_wood.svg") as Texture2D
	_bake_grid()
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_deck(pt: Vector2) -> bool:
	for rv in DECK_RECTS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_wall(pt: Vector2) -> bool:
	for rv in WALL_RECTS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _in_window(pt: Vector2) -> bool:
	for rv in WINDOW_RECTS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

func _bake_grid() -> void:
	_fg_cells.clear()
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)

			# 1) 独立式门店挑檐屋顶（2 行厚 y ∈ [144, 180]，左右挑出墙体 12px）
			if SHOP_ROOF.has_point(pt):
				var is_ridge := (wy < SHOP_ROOF.position.y + CELL_H)
				var rbg := Color("#7d452e") if is_ridge else Color("#9e5a3c")
				var rfg := C_WALL_TOP_FG if is_ridge else Color("#e6c79c")
				var rch := "▀" if is_ridge else ("▄" if (c % 2 == 0) else "▒")
				_fg_cells.append([Vector2(px, py), rch, rfg, rbg])
				continue

			# 2) 门店高挑 4 行竖直立面（y ∈ [180, 252]：屋檐重投影 + 砖墙 + 暖光橱窗 + 门楣雨棚 + 落地木门 + 石质墙裙）
			if SHOP_BODY.has_point(pt):
				var is_eave_shadow := (wy < 198.0)
				var is_plinth := (wy >= 234.0)
				var is_corner := (wx < SHOP_BODY.position.x + CELL_W or wx > SHOP_BODY.end.x - CELL_W)
				# 中央门厅区（x ∈ [576, 704]）
				if wx >= 576.0 and wx <= 704.0:
					if is_eave_shadow:
						# 门口挑出木质雨棚（红褐/暖木条纹）
						var abg := Color("#6b3f22") if (c % 2 == 0) else Color("#8f5930")
						_fg_cells.append([Vector2(px, py), "▄", C_WOOD_FG, abg])
					else:
						var is_post := (wx < 592.0 or wx > 688.0)
						var is_lintel := (wy < 216.0)
						if is_post:
							_fg_cells.append([Vector2(px, py), "║", C_WOOD_FG, C_WOOD_BG.darkened(0.28)])
						elif is_lintel:
							_fg_cells.append([Vector2(px, py), "═" if (c % 2 == 0) else "╬", C_WIN_FG, Color("#4a2f18")])
						else:
							# 双开暖光木门板（中缝 c==53 + 对称黄铜门把手 c==52 / c==54，直落地坪 y = 252）
							var dch := "│" if (c == 53) else ("◉" if (wy >= 216.0 and wy < 234.0 and (c == 52 or c == 54)) else "▒")
							var dbg := Color("#7d522a").lerp(Color("#a36f39"), 0.25 if is_plinth else 0.0)
							var dfg := C_WIN_FG if (dch == "◉") else Color("#4a2d14")
							_fg_cells.append([Vector2(px, py), dch, dfg, dbg])
					continue

				# 两侧 4 行高砖墙立面 + 居中暖光橱窗
				if _in_window(pt):
					var wch := "╬" if (c % 2 == 0) else "░"
					_fg_cells.append([Vector2(px, py), wch, C_WIN_FG, C_WIN_BG])
				elif is_corner:
					# 建筑左右转角石柱（强化立面边界与厚重感）
					var pbg := Color("#3b4457") if not is_eave_shadow else Color("#242a38")
					_fg_cells.append([Vector2(px, py), "║", C_CURB_FG.darkened(0.15), pbg])
				elif is_eave_shadow:
					# 屋檐正下方 1 行重投影（立刻拉出挑檐纵深感！）
					_fg_cells.append([Vector2(px, py), "▓" if (h % 2 == 0) else "▒", C_WALL_FRONT_FG.darkened(0.35), C_WALL_FRONT_BG.darkened(0.38)])
				elif is_plinth:
					# 底行石质墙裙基座（稳稳扎根地面）
					_fg_cells.append([Vector2(px, py), "▒" if (c % 3 == 0) else "─", C_CURB_FG.darkened(0.25), Color("#3c465c")])
				else:
					var ch := "▓" if (h % 3 == 0) else "▒"
					_fg_cells.append([Vector2(px, py), ch, C_WALL_FRONT_FG, C_WALL_FRONT_BG])
				continue

			if _in_deck(pt):
				# 门口地面 1 行石质门槛踏步（y ∈ [252, 270]，贴地铺在门前）
				if wx >= 576.0 and wx <= 704.0 and wy >= 252.0 and wy < 270.0:
					_fg_cells.append([Vector2(px, py), "═", C_CURB_FG, Color("#4a5873")])
					continue

				var on_walk := (
					(wy >= 350.0 and wy <= 442.0)
					or (wx >= 588.0 and wx <= 692.0 and wy >= 252.0 and wy <= 442.0)
				)
				var bg := C_WALK_BG if on_walk else C_CONCRETE_BG
				var fg := C_WALK_FG if on_walk else C_CONCRETE_FG
				var ch := " "
				if on_walk:
					if _h2(c / 3, r) % 21 == 0 and (h % 2 == 0):
						ch = MECH_GLYPHS[h % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH
					else:
						var wp := ["·", " ", " ", ".", "∙", " ", ","]
						ch = wp[h % wp.size()]
				else:
					var seg_h := _h2(c / 4, r / 2)
					if seg_h % 5 == 0:
						bg = C_CONCRETE_BG.lightened(0.05)
					elif seg_h % 5 == 1:
						bg = C_CONCRETE_BG.darkened(0.06)
					if h % 11 == 0:
						ch = "▒"
						fg = C_RUST_FG.darkened(0.24) if (h % 33 == 0) else C_CONCRETE_FG.darkened(0.10)
					elif h % 19 == 0:
						ch = MECH_GLYPHS[h % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH
					else:
						var cp := [" ", "·", ".", " ", " ", ","]
						ch = cp[h % cp.size()]

				var dn := _in_deck(pt + Vector2(0.0, -CELL_H)) or _in_wall(pt + Vector2(0.0, -CELL_H))
				var ds := _in_deck(pt + Vector2(0.0, CELL_H))
				var dw := _in_deck(pt + Vector2(-CELL_W, 0.0))
				var de := _in_deck(pt + Vector2(CELL_W, 0.0))
				if not ds:
					bg = C_CURB_BG
					fg = C_RUST_FG if (h % 6 == 0) else C_CURB_FG
					ch = "▀" if (h % 4 != 0) else "▒"
				elif not dn:
					bg = C_CURB_BG.darkened(0.12)
					fg = C_CURB_FG.darkened(0.18)
					ch = "─" if (h % 5 != 0) else "┬"
				elif not dw or not de:
					bg = C_CURB_BG.darkened(0.06)
					fg = C_CURB_FG.darkened(0.12)
					ch = "▌" if not dw else "▐"

				# 贴北墙根部阴影（1 格硬影）
				if _in_wall(pt + Vector2(0.0, -CELL_H)):
					bg = bg.darkened(0.32)

				# 暖灯 + 橱窗离散阶跃暖光照
				var glow := 0.0
				for lp in LAMPS:
					var dist := pt.distance_to(lp)
					if dist < 155.0:
						glow = maxf(glow, 1.0 - dist / 155.0)
				if glow > 0.0:
					var band := floorf(glow * 3.0) / 3.0
					bg = bg.lerp(Color("#7a5c32"), band * 0.48)
					fg = fg.lerp(C_WARM_GLOW, band * 0.42)
				_fg_cells.append([Vector2(px, py), ch, fg, bg])
			else:
				var n1 := _in_deck(pt + Vector2(0.0, -CELL_H))
				var n2 := _in_deck(pt + Vector2(0.0, -CELL_H * 2.0))
				if n1 or n2:
					var bg := C_CLIFF_BG.lightened(0.05) if n1 else C_CLIFF_BG
					var fg := C_RUST_FG.darkened(0.28) if (h % 9 == 0) else C_CLIFF_FG
					var ch := "│" if (c % 2 == 0) else " "
					if n1 and (c % 5 == 0):
						ch = "┼"
					_fg_cells.append([Vector2(px, py), ch, fg, bg])

	if _occluder != null:
		_occluder.wall_groups = []

func _draw() -> void:
	var f := NpcVisual._font()
	for cell in _fg_cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		var fg: Color = cell[2]
		var bg: Color = cell[3]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), bg, true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fg)

	# 极简 SVG 木质长椅（东侧北墙前）
	if _bench_tex != null:
		draw_texture_rect(_bench_tex, Rect2(Vector2(796.0, 266.0), Vector2(108.0, 40.0)), false)
