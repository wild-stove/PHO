class_name Lv1SideRollingScenery
extends Node2D
## 第 1 关支线：台球测绘室 · 前景地表层（z_index = -5，CPhO 41 复 T2 基准）。
## - 深墨绿绒台球测绘台（12×18 粗粝字符格）+ 暖棕红木 3/4 北延护边 + 6 袋口；
## - 台面还原 41 复 T2 图 2a：y 轴 / 30° 经验角扇区 / Q 球撞击 T 球「滑移曲线→纯滚直线」动态演示；
## - 南侧引桥延伸出画面边缘（y = 1020），零显式地名。

const CELL_W := 12.0
const CELL_H := 18.0
const COL_MIN := -10
const COL_MAX := 102
const ROW_MIN := -4
const ROW_MAX := 60

const C_CONCRETE_BG := Color("#262f40")
const C_CONCRETE_FG := Color("#4e5c78")
const C_WALK_BG := Color("#344057")
const C_WALK_FG := Color("#7d8eae")
const C_BAIZE_BG := Color("#1f4a37")
const C_BAIZE_ALT := Color("#255640")
const C_BAIZE_FG := Color("#468c69")
const C_CURB_BG := Color("#52617d")
const C_CURB_FG := Color("#e2d9c5")
const C_CLIFF_BG := Color("#101521")
const C_CLIFF_FG := Color("#424e69")
const C_RUST_FG := Color("#b86342")
const C_RAIL_TOP_BG := Color("#8c4d32")
const C_RAIL_TOP_FG := Color("#f0e6d2")
const C_RAIL_FRONT_BG := Color("#472318")
const C_RAIL_FRONT_FG := Color("#bf7352")
const C_AMBER := Color("#f0b43c")
const C_BONE := Color("#efe6d2")
const C_CYAN := Color("#5ef2e6")
const C_MECH_GLYPH := Color("#5f7396")

const MECH_GLYPHS := [
	"μ", "ω", "φ", "θ", "R", "v", "m", "g", "→", "≈", "≡", "△", "⊥", "F", "p", "L",
]

const DECKS := [
	Rect2(132.0, 90.0, 836.0, 630.0),    # 主测绘室平台
	Rect2(484.0, 702.0, 132.0, 340.0),   # 南侧引桥延伸出界
]

const WALKWAYS := [
	Rect2(496.0, 612.0, 108.0, 430.0),
	Rect2(180.0, 138.0, 740.0, 520.0),
]

const BAIZE_RECT := Rect2(240.0, 162.0, 620.0, 450.0)
## 台球桌南缘嵌入的 1 阶登台木阶（让主角自然走上高出地面 18px 的测绘台面）
const TABLE_STAIR := Rect2(504.0, 612.0, 92.0, 24.0)

## 3/4 立体木质球台护栏（两侧短护墩，顶盖向北伸出 18px）
const RAIL_POSTS := [
	Rect2(204.0, 216.0, 36.0, 144.0),
	Rect2(860.0, 216.0, 36.0, 144.0),
]
const POST_H := 18.0

const LAMPS := [
	Vector2(192.0, 156.0),
	Vector2(908.0, 156.0),
]

var _fg_cells: Array = []
var _occluder: Lv1WallOccluder = null
var _time: float = 0.0

func _ready() -> void:
	z_index = -5
	_occluder = Lv1WallOccluder.new()
	_occluder.name = "WallOccluder"
	add_child(_occluder)
	_bake_grid()
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 1000) * 374761393 + (r + 1000) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

static func _in_any(pt: Vector2, rects: Array) -> bool:
	for rv in rects:
		if (rv as Rect2).has_point(pt):
			return true
	return false

func _bake_grid() -> void:
	_fg_cells.clear()
	var wall_buckets: Array = []
	for pv in RAIL_POSTS:
		var p: Rect2 = pv
		wall_buckets.append({"sort_y": p.position.y + 8.0, "cells": []})

	for r in range(ROW_MIN, ROW_MAX):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(COL_MIN, COL_MAX):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var pt := Vector2(wx, wy)
			var h := _h2(c, r)
			var on_deck := _in_any(pt, DECKS)
			var has_cell := false
			var bg := C_CONCRETE_BG
			var fg := C_CONCRETE_FG
			var ch := ""

			if on_deck:
				has_cell = true
				var on_baize := BAIZE_RECT.has_point(pt)
				var on_apron := (wx >= BAIZE_RECT.position.x and wx <= BAIZE_RECT.end.x and wy > BAIZE_RECT.end.y and wy <= BAIZE_RECT.end.y + CELL_H)
				var on_table_shadow := (wx >= BAIZE_RECT.position.x and wx <= BAIZE_RECT.end.x and wy > BAIZE_RECT.end.y + CELL_H and wy <= BAIZE_RECT.end.y + CELL_H * 2.0)
				var on_walk := _in_any(pt, WALKWAYS)
				if TABLE_STAIR.has_point(pt):
					# 嵌入台球桌南侧立面的木质登台台阶
					var side_cheek := (wx < TABLE_STAIR.position.x + 12.0 or wx > TABLE_STAIR.end.x - 12.0)
					bg = C_RAIL_TOP_BG if side_cheek else Color("#5e3622")
					fg = C_AMBER if side_cheek else C_BONE
					ch = "║" if side_cheek else "═"
				elif on_apron:
					# 台球桌高出地面的 18px 3/4 红木裙板立面（营造清晰桌台高度差！）
					bg = C_RAIL_FRONT_BG.darkened(0.18)
					fg = C_AMBER if (posmod(c, 8) == 0) else C_RAIL_FRONT_FG
					ch = "╬" if (posmod(c, 4) == 0) else ("▄" if (posmod(c, 2) == 0) else "▓")
				elif on_baize:
					# 墨绿台呢 12×18 细腻斜纹与木质边框
					var border := (
						wx < BAIZE_RECT.position.x + CELL_W
						or wx > BAIZE_RECT.end.x - CELL_W
						or wy < BAIZE_RECT.position.y + CELL_H
						or wy > BAIZE_RECT.end.y - CELL_H
					)
					if border:
						bg = C_RAIL_FRONT_BG
						fg = C_AMBER if (h % 9 == 0) else C_RAIL_FRONT_FG
						ch = "═" if (wy < BAIZE_RECT.position.y + CELL_H or wy > BAIZE_RECT.end.y - CELL_H) else "║"
					else:
						bg = C_BAIZE_BG if ((c + r) % 2 == 0) else C_BAIZE_ALT
						fg = C_BAIZE_FG
						if h % 17 == 0:
							ch = MECH_GLYPHS[h % MECH_GLYPHS.size()]
							fg = C_BAIZE_FG.lightened(0.18)
						else:
							var f_pool := ["·", " ", " ", ".", " ", "░", " "]
							ch = f_pool[h % f_pool.size()]
				elif on_walk:
					bg = C_WALK_BG
					fg = C_WALK_FG
					if _h2(c / 3, r) % 23 == 0 and (h % 2 == 0):
						ch = MECH_GLYPHS[_h2(c / 3, r * 3 + 7) % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH.lerp(bg, 0.25)
					else:
						var w_pool := ["·", " ", " ", ".", "∙", " ", ",", " "]
						ch = w_pool[h % w_pool.size()]
				else:
					bg = C_CONCRETE_BG
					var seg_h := _h2(c / 4, r / 2)
					if (posmod(r, 3) == 1 and seg_h % 7 == 0) or (h % 13 == 0):
						ch = MECH_GLYPHS[(seg_h if h % 2 == 0 else h) % MECH_GLYPHS.size()]
						fg = C_MECH_GLYPH
					else:
						fg = C_RUST_FG if (h % 29 == 0) else C_CONCRETE_FG
						var c_pool := [".", ",", ":", "·", "'", " ", "░", " "]
						ch = c_pool[h % c_pool.size()]

				var is_n := not _in_any(pt + Vector2(0.0, -CELL_H), DECKS)
				var is_s := not _in_any(pt + Vector2(0.0, CELL_H), DECKS)
				var is_w := not _in_any(pt + Vector2(-CELL_W, 0.0), DECKS)
				var is_e := not _in_any(pt + Vector2(CELL_W, 0.0), DECKS)
				if on_table_shadow and not (wx >= TABLE_STAIR.position.x and wx <= TABLE_STAIR.end.x):
					# 台球桌底缘紧贴投影（台阶正前方不投阴影）
					bg = bg.darkened(0.48)
					fg = fg.darkened(0.42)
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
				var cliff_depth := 0
				for d in range(1, 5):
					if _in_any(pt + Vector2(0.0, -float(d) * CELL_H), DECKS):
						cliff_depth = d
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

			var post_hit := -1
			for pi in range(RAIL_POSTS.size()):
				var p: Rect2 = RAIL_POSTS[pi]
				var top_r := Rect2(p.position.x, p.position.y - POST_H, p.size.x, p.size.y)
				var front_r := Rect2(p.position.x, p.end.y - POST_H, p.size.x, POST_H)
				var shadow_r := Rect2(p.position.x, p.end.y, p.size.x, CELL_H)
				if front_r.has_point(pt):
					has_cell = true
					post_hit = pi
					bg = C_RAIL_FRONT_BG
					fg = C_RAIL_FRONT_FG
					ch = "▓"
				elif top_r.has_point(pt):
					has_cell = true
					post_hit = pi
					bg = C_RAIL_TOP_BG
					var near_lip := (top_r.end.y - wy <= 14.0)
					fg = C_AMBER if near_lip else C_RAIL_TOP_FG
					ch = "▀" if near_lip else "▓"
				elif shadow_r.has_point(pt) and has_cell:
					bg = bg.darkened(0.42)
					fg = fg.darkened(0.42)

			if not has_cell:
				continue

			if on_deck and post_hit < 0:
				var best_light := 0.0
				for lv in LAMPS:
					var d_l := pt.distance_to(lv as Vector2)
					if d_l < 150.0:
						best_light = maxf(best_light, 1.0 - d_l / 150.0)
				if best_light > 0.02:
					var dither: float = (float(h % 10) - 5.0) * 0.03
					var q: float = floorf(clampf(best_light + dither, 0.0, 1.0) * 3.5) / 3.5
					bg = bg.lerp(Color("#59492e"), q * 0.45)
					fg = fg.lerp(C_BONE, q * 0.55)

			var jitter := (float(h % 13) - 6.0) * 0.007
			bg = Color(clampf(bg.r + jitter, 0.0, 1.0), clampf(bg.g + jitter, 0.0, 1.0), clampf(bg.b + jitter, 0.0, 1.0), bg.a)
			var cell_dict := {"x": px, "y": py, "bg": bg, "fg": fg, "ch": ch}
			_fg_cells.append(cell_dict)
			if post_hit >= 0:
				(wall_buckets[post_hit]["cells"] as Array).append(cell_dict)
	if _occluder != null:
		_occluder.wall_groups = wall_buckets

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

	for pv in RAIL_POSTS:
		var p: Rect2 = pv
		draw_rect(Rect2(p.position.x, p.end.y, p.size.x, 6.0), Color(0.03, 0.04, 0.08, 0.68), true)
	# 台球桌裙板墙根紧贴接触阴影带（台阶出口处断开）
	var apron_root_y := BAIZE_RECT.end.y + CELL_H
	draw_rect(Rect2(BAIZE_RECT.position.x, apron_root_y, TABLE_STAIR.position.x - BAIZE_RECT.position.x, 7.0), Color(0.03, 0.04, 0.08, 0.72), true)
	draw_rect(Rect2(TABLE_STAIR.end.x, apron_root_y, BAIZE_RECT.end.x - TABLE_STAIR.end.x, 7.0), Color(0.03, 0.04, 0.08, 0.72), true)

	# 6 个台球袋口
	for pk in [
		Vector2(256, 178), Vector2(550, 176), Vector2(844, 178),
		Vector2(256, 596), Vector2(550, 598), Vector2(844, 596),
	]:
		draw_circle(pk, 12.0, Color("#070b0f"))
		draw_arc(pk, 12.0, 0.0, TAU, 16, C_AMBER.darkened(0.25), 1.6)

	# 41 复 T2 图 2a 台面粉笔刻线：y 轴 + 30° 经验角扇区 + 滑动抛物线→纯滚直线
	var o := Vector2(550.0, 415.0)
	var c_chalk := Color(0.86, 0.94, 0.90, 0.42)
	var c_30 := Color(0.96, 0.76, 0.30, 0.52)
	# y 轴（竖直向上）与 x 轴
	draw_line(o + Vector2(0.0, 145.0), o + Vector2(0.0, -195.0), c_chalk, 1.5)
	draw_line(o + Vector2(-190.0, 0.0), o + Vector2(190.0, 0.0), c_chalk, 1.3)
	draw_string(f, o + Vector2(8.0, -182.0), "y", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c_chalk)
	draw_string(f, o + Vector2(176.0, -6.0), "x", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c_chalk)
	# 30° 经验角射线 + T 球飞出线 φ
	var ray_t := o + Vector2(-sin(0.56) * 185.0, -cos(0.56) * 185.0)
	var ray_q := o + Vector2(sin(0.5236) * 185.0, -cos(0.5236) * 185.0)
	draw_line(o, ray_t, Color(0.42, 0.88, 0.86, 0.45), 1.6)
	draw_line(o, ray_q, c_30, 1.6)
	draw_string(f, o + Vector2(-34.0, -62.0), "φ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.42, 0.88, 0.86, 0.65))
	draw_string(f, o + Vector2(18.0, -62.0), "θ≈30°", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c_30)

	# 实时小动画：Q 球上撞 T 球，T 球沿 φ 飞出，Q 球先沿抛物线滑移再转 30° 纯滚直线！
	var cyc := fmod(_time, 4.2)
	var q_pos := o + Vector2(0.0, 130.0)
	var t_pos := o + Vector2(-12.0, -14.0)
	if cyc < 1.1:
		var u := cyc / 1.1
		q_pos = (o + Vector2(0.0, 130.0)).lerp(o + Vector2(4.0, 4.0), u)
	else:
		var u2 := clampf((cyc - 1.1) / 2.4, 0.0, 1.0)
		t_pos = (o + Vector2(-12.0, -14.0)).lerp(ray_t, u2)
		# Q 球先向右偏转（滑移段抛物线），随后切入 30° 纯滚直线
		var q_mid := o + Vector2(78.0, -56.0)
		if u2 < 0.45:
			var s := u2 / 0.45
			q_pos = o.lerp(q_mid, s) + Vector2(18.0 * sin(s * PI), 14.0 * sin(s * PI))
		else:
			var s2 := (u2 - 0.45) / 0.55
			q_pos = q_mid.lerp(ray_q + Vector2(20.0, -12.0), s2)
	draw_circle(t_pos, 10.0, Color("#e85d4a"))
	draw_arc(t_pos, 10.0, 0.0, TAU, 16, C_BONE, 1.4)
	draw_string(f, t_pos + Vector2(-4.0, 4.0), "T", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, C_BONE)
	draw_circle(q_pos, 10.0, C_BONE)
	draw_arc(q_pos, 10.0, 0.0, TAU, 16, Color("#243045"), 1.4)
	draw_string(f, q_pos + Vector2(-4.5, 4.0), "Q", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#182030"))
