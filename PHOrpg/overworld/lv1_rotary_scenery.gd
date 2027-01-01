class_name Lv1RotaryScenery
extends Node2D
## 第 1 关《惯性牢笼》旋转回廊 · 前景地表层（z_index = -5，CPhO 42 复 T6 · v16 基准）。
## - 中央为巨型圆形转速仪大厅（外圆环半径 580px，内轴承井 248px）；
## - 西入口引桥接 lv1_corr_1，东出口引桥通 lv1_hub_shop，东北支线引桥通 lv1_side_coupled；
## - 东北耳室藏着 CASIO fx-991CN X（需绕南弧过旋转地面才能拿到）；北弧设一道断隔墙，确保主线必经南弧「角动量定理」。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -24
const COL_MAX := 172
const ROW_MIN := 0
const ROW_MAX := 88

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
const C_AMBER := Color("#f0b43c")
const C_BONE := Color("#efe6d2")
const C_CYAN := Color("#5ef2e6")
const C_MECH_GLYPH := Color("#5f7396")

const MECH_GLYPHS := [
	"ω", "θ", "τ", "α", "L", "I", "r", "k", "Σ", "Φ", "Ω", "≈", "≡", "→", "⊥",
]

const CENTER := Vector2(900.0, 800.0)
const Y_SQUASH := 0.78          # 3/4 Top-Down 透视压扁系数（圆环按 4:3 椭圆投影）
const RING_OUTER_R := 560.0     # 主旋转转盘外缘（d ∈ [256, 560] 全圈旋转）
const LEFT_SAFE_R := 668.0      # 左半圈（180°）外扩不旋转安全扇环外缘（d ∈ [560, 668], x <= 900）
const RING_INNER_R := 256.0

## 矩形扩展翼（东西引桥 + 左耳台及其向北延伸的简正模支线路 + 东北 991 检修台）
const EXTRA_DECKS := [
	Rect2(-240.0, 728.0, 620.0, 144.0),  # 西侧引桥延伸出界
	Rect2(1420.0, 728.0, 620.0, 144.0),  # 东侧引桥延伸出界
	Rect2(204.0, 198.0, 324.0, 324.0),   # 左耳台（简正模支线入口广场）
	Rect2(300.0, -60.0, 132.0, 276.0),   # 左耳台向北延伸至屏边的简正模支线路（通 lv1_side_coupled）
	Rect2(432.0, 414.0, 132.0, 180.0),   # 左耳台联络栈桥
	Rect2(1320.0, 288.0, 360.0, 216.0),  # 东北耳台（CASIO fx-991CN X 拾取区）
	Rect2(1224.0, 432.0, 156.0, 162.0),  # 东北耳台联络栈桥
]

## 中央圆环正北防绕过隔断墙（贯穿左半安全扇环与内环，强制主线走南弧过「角动量定理」）
const NORTH_DIVIDER := Rect2(876.0, 284.0, 48.0, 316.0)
const WALL_H := 36.0

const LAMPS := [
	Vector2(180.0, 744.0),
	Vector2(436.0, 270.0),
	Vector2(736.0, 1140.0),
	Vector2(1452.0, 744.0),
]

var _fg_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _time: float = 0.0
var _ring_angle: float = 0.0
var _console_tex: Texture2D = null

func _ready() -> void:
	z_index = -5
	var svg_path := "res://art/props/striker_console.svg"
	if FileAccess.file_exists(svg_path):
		var img := Image.new()
		if img.load_svg_from_buffer(FileAccess.get_file_as_bytes(svg_path), 1.0) == OK:
			_console_tex = ImageTexture.create_from_image(img)
	elif ResourceLoader.exists(svg_path):
		_console_tex = load(svg_path) as Texture2D
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	_bake_grid()
	_build_cell_colliders()
	queue_redraw()

## 按 12×18 字符格精确生成贴合每一个边缘字符的矩形碰撞箱（按行合并连续格，零缝隙、零突出、南沿含路缘石唇）
func _build_cell_colliders() -> void:
	var holder := get_node_or_null("AutoCellColliders")
	if holder != null:
		holder.queue_free()
	holder = Node2D.new()
	holder.name = "AutoCellColliders"
	add_child(holder)

	var c_start := -2      # x = -24（西屏边封口外侧）
	var c_end := 152       # x = 1824（东屏边封口外侧）
	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var run_c0 := -9999
		for c in range(c_start, c_end + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var pt := Vector2(wx, wy)
			var solid := false
			if c < c_end:
				var inside := _in_deck(pt)
				if not inside:
					# 紧邻可行走区的非行走格（涵盖外周界 + 中央轴承井内圈）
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
					# 外缘南沿路缘石唇（▀ 行）：纳入碰撞箱防止脚底踩出悬崖
					var d := _ellip_dist(pt)
					if d > RING_INNER_R + 36.0 and not _in_deck(pt + Vector2(0.0, CELL_H)):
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

func _process(delta: float) -> void:
	_time += delta
	var lm := get_parent().get_node_or_null("RotaryLandmark")
	var omega := float(lm.call("current_omega")) if lm != null else 2.40
	var ratio := float(lm.call("omega_ratio")) if lm != null else 1.0
	_ring_angle = fmod(_ring_angle + omega * 0.48 * delta, TAU)
	# 主旋转圆盘（d ∈ [RING_INNER_R, RING_OUTER_R]）严格按 ω(t) 实时变速带动主角：
	# 稳态 ω₀ 对应 ~245 px/s；章动至 θ_M 谷底时降至 ~55 px/s（慢速通行窗口），摆回 θ_min 时则加速！
	if GameState.top() == GameState.Mode.OVERWORLD:
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p != null and p.has_method("add_external_drift"):
			var d := _ellip_dist(p.global_position)
			if d > RING_INNER_R and d < RING_OUTER_R:
				var rel := p.global_position - CENTER
				var tan_v := Vector2(-rel.y / Y_SQUASH, rel.x * Y_SQUASH)
				if tan_v.length_squared() > 0.001:
					var tang_spd := clampf(245.0 * ratio, 42.0, 340.0)
					p.call("add_external_drift", tan_v.normalized() * tang_spd)
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_extra(pt: Vector2) -> bool:
	for rv in EXTRA_DECKS:
		if (rv as Rect2).has_point(pt):
			return true
	return false

static func _ellip_dist(pt: Vector2) -> float:
	var dv := pt - CENTER
	return Vector2(dv.x, dv.y / Y_SQUASH).length()

static func _in_deck(pt: Vector2) -> bool:
	var d := _ellip_dist(pt)
	if d <= RING_INNER_R + 12.0:
		return false
	if d <= RING_OUTER_R:
		return true
	# 左半圈 180° 外扩静止安全扇环
	if pt.x <= CENTER.x and d <= LEFT_SAFE_R:
		return true
	return _in_extra(pt)

func _bake_grid() -> void:
	_fg_cells.clear()
	var wall_bucket: Array = []

	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)
			var on_deck := _in_deck(pt)
			var has_cell := false
			var bg := C_CONCRETE_BG
			var fg := C_CONCRETE_FG
			var ch := ""

			if on_deck:
				has_cell = true
				var d := _ellip_dist(pt)
				var on_left_safe := (pt.x <= CENTER.x and d > RING_OUTER_R and d <= LEFT_SAFE_R)
				var on_walk := (
					on_left_safe
					or (d >= 370.0 and d <= 450.0)
					or (wy >= 756.0 and wy <= 844.0)
				)
				if on_walk:
					bg = C_WALK_BG
					fg = C_WALK_FG
					if _h2(c / 3, r) % 23 == 0 and (h % 2 == 0):
						ch = MECH_GLYPHS[_h2(c / 3, r * 3 + 7) % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH.lerp(bg, 0.25)
					else:
						var w_pool := ["·", " ", " ", ".", "·", " ", ",", " "]
						ch = w_pool[h % w_pool.size()]
				else:
					bg = C_CONCRETE_BG
					var seg_h := _h2(c / 4, r / 2)
					if (posmod(r, 3) == 1 and seg_h % 7 == 0 and (h % 3 != 0)) or (h % 13 == 0):
						ch = MECH_GLYPHS[(seg_h if h % 2 == 0 else h) % MECH_GLYPHS.size()]
						fg = C_RUST_FG.lerp(bg, 0.22) if (h % 19 == 0) else C_MECH_GLYPH
					else:
						fg = C_RUST_FG if (h % 29 == 0) else C_CONCRETE_FG
						var c_pool := [".", ",", ":", "·", "'", " ", "░", " "]
						ch = c_pool[h % c_pool.size()]

				var is_n := not _in_deck(pt + Vector2(0.0, -CELL_H))
				var is_s := not _in_deck(pt + Vector2(0.0, CELL_H))
				var is_w := not _in_deck(pt + Vector2(-CELL_W, 0.0))
				var is_e := not _in_deck(pt + Vector2(CELL_W, 0.0))
				# 只在外缘画护栏/路缘（内缘由 RotaryLandmark 轴承井承接）
				if d > RING_INNER_R + 36.0:
					if is_n:
						bg = bg.darkened(0.15)
						fg = C_AMBER if (h % 17 == 0) else Color("#95a6c4")
						ch = "╤" if (posmod(c, 4) == 0) else "═"
					elif is_s:
						bg = C_CURB_BG
						fg = C_BONE if (h % 3 != 0) else C_RUST_FG
						ch = "▀" if (h % 4 != 0) else "▓"
					elif is_w or is_e:
						bg = C_CURB_BG.darkened(0.10)
						fg = Color("#8fa0bf")
						ch = "▌" if is_w else "▐"
			else:
				var d := _ellip_dist(pt)
				if d > RING_INNER_R + 12.0:
					var cliff_depth := 0
					for dd in range(1, 5):
						if _in_deck(pt + Vector2(0.0, -float(dd) * CELL_H)):
							cliff_depth = dd
							break
					if cliff_depth in [1, 2, 3]:
						has_cell = true
						bg = C_CLIFF_BG
						fg = C_RUST_FG if (h % 8 == 0) else C_CLIFF_FG
						ch = "╠" if (cliff_depth == 1 and posmod(c, 4) == 0) else ("║" if cliff_depth == 2 else "═")
					elif cliff_depth == 4:
						has_cell = true
						bg = Color(0.02, 0.03, 0.06, 0.72)
						fg = Color("#181f2e")
						ch = "░" if (h % 3 == 0) else ""

			# 正北防绕过隔断墙（3/4 北延 WALL_H=36px）
			var hit_wall := false
			var top_r := Rect2(NORTH_DIVIDER.position.x, NORTH_DIVIDER.position.y - WALL_H, NORTH_DIVIDER.size.x, NORTH_DIVIDER.size.y)
			var front_r := Rect2(NORTH_DIVIDER.position.x, NORTH_DIVIDER.end.y - WALL_H, NORTH_DIVIDER.size.x, WALL_H)
			var shadow_r := Rect2(NORTH_DIVIDER.position.x, NORTH_DIVIDER.end.y, NORTH_DIVIDER.size.x, CELL_H)
			if front_r.has_point(pt):
				has_cell = true
				hit_wall = true
				bg = C_WALL_FRONT_BG
				fg = C_WALL_FRONT_FG
				ch = "▓"
			elif top_r.has_point(pt):
				has_cell = true
				hit_wall = true
				bg = C_WALL_TOP_BG
				var near_lip := (top_r.end.y - wy <= 16.0)
				fg = C_AMBER if near_lip else C_WALL_TOP_FG
				ch = "▀" if near_lip else ("█" if (h % 4 == 0) else "▓")
			elif shadow_r.has_point(pt) and has_cell:
				bg = bg.darkened(0.42)
				fg = fg.darkened(0.42)

			if not has_cell:
				continue

			if on_deck and not hit_wall:
				var best_light := 0.0
				for lv in LAMPS:
					var d_l := pt.distance_to(lv as Vector2)
					if d_l < 140.0:
						best_light = maxf(best_light, 1.0 - d_l / 140.0)
				if best_light > 0.02:
					var dither: float = (float(h % 10) - 5.0) * 0.03
					var q: float = floorf(clampf(best_light + dither, 0.0, 1.0) * 3.5) / 3.5
					bg = bg.lerp(Color("#59492e"), q * 0.50)
					fg = fg.lerp(C_BONE, q * 0.62)

			var jitter := (float(h % 13) - 6.0) * 0.007
			bg = Color(clampf(bg.r + jitter, 0.0, 1.0), clampf(bg.g + jitter, 0.0, 1.0), clampf(bg.b + jitter, 0.0, 1.0), bg.a)
			var cell_dict := {"x": px, "y": py, "bg": bg, "fg": fg, "ch": ch}
			_fg_cells.append(cell_dict)
			if hit_wall:
				wall_bucket.append(cell_dict)

	if _occluder != null:
		_occluder.wall_groups = [{"sort_y": NORTH_DIVIDER.position.y + 8.0, "cells": wall_bucket}]

func _draw() -> void:
	var f := NpcVisual._font()
	for cv in _fg_cells:
		var cell: Dictionary = cv
		var px: float = cell["x"]
		var py: float = cell["y"]
		draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), cell["bg"], true)
		var ch: String = cell["ch"]
		if ch != "" and ch != " ":
			draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell["fg"])

	draw_rect(Rect2(NORTH_DIVIDER.position.x, NORTH_DIVIDER.end.y, NORTH_DIVIDER.size.x, 6.0), Color(0.03, 0.04, 0.08, 0.68), true)

	# 旋转圆盘（R=560）与左半 180° 外扩静止安全扇环的分界弧线 + 旋转辐射刻度
	var lm := get_parent().get_node_or_null("RotaryLandmark")
	var in_slow := (lm != null and float(lm.call("omega_ratio")) < 0.72)
	var c_spoke := Color(0.37, 0.95, 0.90, 0.34) if in_slow else Color(0.95, 0.72, 0.25, 0.34)
	var seam_pts := PackedVector2Array()
	for k in range(33):
		# 左半 180°（PI*0.5 -> PI*1.5）绘制清晰转盘与静止安全扇环的分界线
		var ang := PI * 0.5 + float(k) * PI / 32.0
		seam_pts.append(CENTER + Vector2(cos(ang) * RING_OUTER_R, sin(ang) * RING_OUTER_R * Y_SQUASH))
	draw_polyline(seam_pts, c_spoke.lightened(0.22), 2.4)

	for i in range(12):
		var a := _ring_angle + float(i) * TAU / 12.0
		var p0 := CENTER + Vector2(cos(a) * (RING_INNER_R + 22.0), sin(a) * (RING_INNER_R + 22.0) * Y_SQUASH)
		var p1 := CENTER + Vector2(cos(a) * (RING_OUTER_R - 14.0), sin(a) * (RING_OUTER_R - 14.0) * Y_SQUASH)
		if not NORTH_DIVIDER.grow(18.0).has_point((p0 + p1) * 0.5):
			draw_line(p0, p1, c_spoke, 2.0)
			var mid := CENTER + Vector2(cos(a) * 410.0, sin(a) * 410.0 * Y_SQUASH)
			var tv := Vector2(-sin(a), cos(a) * Y_SQUASH).normalized() * 14.0
			draw_line(mid, mid + tv, c_spoke.lightened(0.25), 2.2)

	# 42 复 T6 张角控制台指示盘（位于左半 180° 静止安全扇环内，稳稳操作不旋转）
	_draw_spread_console(f, Vector2(292.0, 800.0))

func _draw_spread_console(_f: Font, pos: Vector2) -> void:
	var lm := get_parent().get_node_or_null("RotaryLandmark")
	var ratio := float(lm.call("omega_ratio")) if lm != null else 1.0
	var ready_hit := (lm != null and bool(lm.call("is_in_strike_window")))
	var in_slow := ratio < 0.72
	# 底座状态光圈（无文字，纯视觉信号：准星对齐亮电青，慢速谷底常亮青绿）
	var ring_col := C_CYAN if (ready_hit or in_slow) else Color(0.94, 0.70, 0.24, 0.35)
	draw_circle(pos + Vector2(0.0, 4.0), 34.0 if ready_hit else 28.0, Color(ring_col.r, ring_col.g, ring_col.b, 0.18 if ready_hit else 0.08))
	draw_arc(pos + Vector2(0.0, 4.0), 31.0, 0.0, TAU, 28, ring_col, 2.2 if ready_hit else 1.3)
	if _console_tex != null:
		draw_texture_rect(_console_tex, Rect2(pos - Vector2(28.0, 32.0), Vector2(56.0, 56.0)), false)
	# 底部紧凑分段角速度表 ω(t)（无汉字）
	var bar_bg := Rect2(pos.x - 24.0, pos.y + 24.0, 48.0, 6.0)
	draw_rect(bar_bg, Color("#0c101a"), true)
	var bw := clampf(ratio * 32.0, 5.0, 48.0)
	draw_rect(Rect2(bar_bg.position, Vector2(bw, 6.0)), C_CYAN if in_slow else C_AMBER, true)
	draw_rect(bar_bg, Color("#687b9e"), false, 1.0)
