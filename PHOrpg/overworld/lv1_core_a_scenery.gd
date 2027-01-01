class_name Lv1CoreAScenery
extends Node2D
## 第 1 关《惯性牢笼》核心领域 / 方形门 · 精简单门关底前院（z_index = -5）。
## - 南入口引桥接 lv1_inverted 北方卡皮察悬桥；
## - 前院左前设战前最后存档点 SaveCoreA；正北矗立厚重钢铁高墙与「方形门」（Undertale 高立面比例：2 行挑檐顶 + 4 行 72px 钢铁石墙立面）；
## - 门面刻有一枚在金色方框内缓缓水平平移的金色 a；主线大 BOSS a 静立门前守门，击败后方形门向两侧滑开露出青光离章入口。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -4
const COL_MAX := 112
const ROW_MIN := 0
const ROW_MAX := 44

const C_FORE_BG := Color("#262f40")
const C_FORE_FG := Color("#4e5c78")
const C_WALK_BG := Color("#344057")
const C_WALK_FG := Color("#7d8eae")
const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_RUST_FG := Color("#b86342")
const C_WALL_ROOF_BG := Color("#3d4a63")
const C_WALL_ROOF_FG := Color("#efe6d2")
const C_WALL_FACE_BG := Color("#212a3d")
const C_WALL_FACE_FG := Color("#697da3")
const C_GOLD := Color("#ffb82e")
const C_CYAN := Color("#3df5ea")

const DECK_RECTS := [
	Rect2(564.0, 576.0, 152.0, 216.0),   # 南入口引桥（延伸出界，接 lv1_inverted）
	Rect2(360.0, 270.0, 560.0, 324.0),   # 关底前院主平台
]

## 北侧钢铁圣殿墙（内收居中于平台北缘，2 行挑檐顶 y ∈ [162, 198] + 4 行高立面 y ∈ [198, 270]）
const WALL_ROOF := Rect2(396.0, 162.0, 488.0, 36.0)
const WALL_BODY := Rect2(408.0, 198.0, 464.0, 72.0)
const DOOR_RECT := Rect2(564.0, 198.0, 152.0, 72.0)

const LAMPS := [
	Vector2(456.0, 396.0),
	Vector2(824.0, 396.0),
]

var _fg_cells: Array = []
var _time: float = 0.0
var _door_open: bool = false
var _door_slide: float = 0.0

func _ready() -> void:
	z_index = -5
	_bake_grid()
	_build_cell_colliders()
	queue_redraw()

func set_door_open(v: bool) -> void:
	_door_open = v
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

func _build_cell_colliders() -> void:
	var holder := get_node_or_null("AutoCellColliders")
	if holder != null:
		holder.queue_free()
	holder = Node2D.new()
	holder.name = "AutoCellColliders"
	add_child(holder)

	var c_start := 0
	var c_end := 108
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var run_c0 := -9999
		for c in range(c_start, c_end + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var pt := Vector2(wx, wy)
			var solid := false
			if c < c_end:
				var walk := _in_deck(pt)
				if not walk:
					var touches_walk := false
					for dr in [-1, 0, 1]:
						for dc in [-1, 0, 1]:
							if dr == 0 and dc == 0:
								continue
							if _in_deck(pt + Vector2(float(dc) * CELL_W, float(dr) * CELL_H)):
								touches_walk = true
								break
						if touches_walk:
							break
					solid = touches_walk
				else:
					if not _in_deck(pt + Vector2(0.0, CELL_H)):
						solid = true
			if solid and run_c0 == -9999:
				run_c0 = c
			elif not solid and run_c0 != -9999:
				var cnt := c - run_c0
				var sr := StaticRect.new()
				sr.size = Vector2(float(cnt) * CELL_W, CELL_H)
				sr.position = Vector2((float(run_c0) + float(cnt) * 0.5) * CELL_W, wy)
				holder.add_child(sr)
				run_c0 = -9999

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

			# 1) 北侧钢铁高墙挑檐顶（2 行厚，左右各挑出墙体 12px）
			if WALL_ROOF.has_point(pt):
				var is_ridge := (wy < WALL_ROOF.position.y + CELL_H)
				var is_door_top := (wx >= DOOR_RECT.position.x and wx <= DOOR_RECT.end.x)
				var rbg := (Color("#4c5a78") if is_door_top else C_WALL_ROOF_BG)
				if is_ridge:
					rbg = rbg.darkened(0.14)
				var rfg := C_GOLD if (is_door_top and not is_ridge) else C_WALL_ROOF_FG
				var rch := "▀" if is_ridge else ("▄" if (c % 2 == 0) else "▒")
				_fg_cells.append([Vector2(px, py), rch, rfg, rbg])
				continue

			# 2) 北侧 4 行高钢铁石墙立面（中间 DOOR_RECT 留给动态「方形门」绘制）
			if WALL_BODY.has_point(pt):
				if DOOR_RECT.has_point(pt):
					continue
				var is_eave_shadow := (wy < 216.0)
				var is_plinth := (wy >= 252.0)
				var is_corner := (wx < WALL_BODY.position.x + CELL_W or wx > WALL_BODY.end.x - CELL_W or absf(wx - DOOR_RECT.position.x) < CELL_W or absf(wx - DOOR_RECT.end.x) < CELL_W)
				if is_corner:
					_fg_cells.append([Vector2(px, py), "║", C_CURB_FG.darkened(0.15), Color("#323d54") if not is_eave_shadow else Color("#1b2230")])
				elif is_eave_shadow:
					_fg_cells.append([Vector2(px, py), "▓" if (h % 2 == 0) else "▒", C_WALL_FACE_FG.darkened(0.35), C_WALL_FACE_BG.darkened(0.38)])
				elif is_plinth:
					_fg_cells.append([Vector2(px, py), "▒" if (c % 3 == 0) else "─", C_CURB_FG.darkened(0.25), Color("#354159")])
				else:
					_fg_cells.append([Vector2(px, py), "▓" if (h % 3 == 0) else "▒", C_WALL_FACE_FG, C_WALL_FACE_BG])
				continue

			if _in_deck(pt):
				# 门口石质门槛踏步
				if wx >= 564.0 and wx <= 716.0 and wy >= 270.0 and wy < 288.0:
					_fg_cells.append([Vector2(px, py), "═", C_CURB_FG, Color("#4a5873")])
					continue

				var on_walk := (wx >= 588.0 and wx <= 692.0)
				var bg := C_WALK_BG if on_walk else C_FORE_BG
				var fg := C_WALK_FG if on_walk else C_FORE_FG
				var ch := " "
				if on_walk:
					if (c % 4 == 0) and (r % 3 == 0):
						ch = "→"
						fg = Color("#6379a3")
					else:
						var wp := ["·", " ", " ", ".", "∙", " "]
						ch = wp[h % wp.size()]
				else:
					var seg_h := _h2(c / 4, r / 2)
					if seg_h % 5 == 0:
						bg = bg.lightened(0.05)
					elif seg_h % 5 == 1:
						bg = bg.darkened(0.05)
					if h % 11 == 0:
						ch = "▒"
						fg = C_RUST_FG.darkened(0.24) if (h % 33 == 0) else fg.darkened(0.10)
					elif (c % 6 == 0) and (r % 4 == 0):
						ch = "→"
						fg = Color("#54678a")
					else:
						ch = "·" if (h % 6 == 0) else " "

				var dn := _in_deck(pt + Vector2(0.0, -CELL_H)) or WALL_BODY.has_point(pt + Vector2(0.0, -CELL_H))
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

				# 贴北墙根部阴影
				if WALL_BODY.has_point(pt + Vector2(0.0, -CELL_H)):
					bg = bg.darkened(0.32)

				var glow := 0.0
				for lp in LAMPS:
					var dist := pt.distance_to(lp)
					if dist < 145.0:
						glow = maxf(glow, 1.0 - dist / 145.0)
				if glow > 0.0:
					var band := floorf(glow * 3.0) / 3.0
					bg = bg.lerp(Color("#6b5839"), band * 0.38)
					fg = fg.lerp(C_GOLD, band * 0.32)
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

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt
	var target := 1.0 if _door_open else 0.0
	_door_slide = lerpf(_door_slide, target, clampf(dt * 4.5, 0.0, 1.0))
	queue_redraw()

func _draw() -> void:
	var f := NpcVisual._font()
	for cell in _fg_cells:
		var pos: Vector2 = cell[0]
		var ch: String = cell[1]
		draw_rect(Rect2(pos, Vector2(CELL_W + 0.5, CELL_H + 0.5)), cell[3], true)
		if ch != " ":
			draw_string(f, pos + Vector2(0.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell[2])

	# 门内青光离章通道底色（方形门滑开后露出通往下一章的青光门洞）
	draw_rect(DOOR_RECT, Color("#123642"), true)
	draw_rect(DOOR_RECT.grow(-6.0), Color("#1f5e70"), true)
	draw_rect(DOOR_RECT, C_CYAN, false, 2.0)

	# 厚重金属「方形门」（4 行高 72px，关闭时居中刻有在方框内缓缓水平平移的金色 a；推开后向两侧滑开）
	var half_w := 76.0 * (1.0 - _door_slide)
	if half_w > 2.0:
		var r_left := Rect2(564.0, 198.0, half_w, 72.0)
		var r_right := Rect2(716.0 - half_w, 198.0, half_w, 72.0)
		draw_rect(r_left, Color("#242f45"), true)
		draw_rect(r_right, Color("#242f45"), true)
		draw_rect(r_left, Color("#8b9ec2"), false, 2.0)
		draw_rect(r_right, Color("#8b9ec2"), false, 2.0)
		if _door_slide < 0.15:
			var sq := Rect2(596.0, 210.0, 88.0, 48.0)
			draw_rect(sq, Color("#111726"), true)
			draw_rect(sq, C_GOLD, false, 2.2)
			var ax := 640.0 + sin(_time * 1.15) * 26.0
			draw_string(f, Vector2(ax - 6.0, 240.0), "a", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C_GOLD)
