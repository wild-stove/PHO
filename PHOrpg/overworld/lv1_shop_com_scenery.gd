class_name Lv1ShopComScenery
extends Node2D
## 第 1 关「质心」商店 Top-Down 3/4 精致字符建筑室内布景（12×18 字符格 + 逐格底色/纹理 + 暖光氛围 + 动态细节）。
## 严格对齐 lv1_shop_com.tscn 碰撞体与调查点（66×30 格 = 792×540，居中于 960×720，唯一南门）。

const CELL_W := 12.0
const CELL_H := 18.0
const COLS := 66
const ROWS := 30
const ORIGIN := Vector2(84.0, 90.0)

# 温暖深胡桃木 + 暖米白灰泥 + 墨绿黑板 + 暖黄台灯/吊灯的物理培优书房配色（与第 1 章深色大世界无缝衔接）
const C_VOID := Color("#0d1018")
const C_WALL_TOP_BG := Color("#4c3a2b")
const C_WALL_TOP_FG := Color("#d8b98c")
const C_WALL_UPPER_BG := Color("#332c28")
const C_WALL_UPPER_ALT := Color("#3b332e")
const C_WALL_UPPER_FG := Color("#73665b")
const C_WAINSCOT_BG := Color("#2a2019")
const C_WAINSCOT_FG := Color("#5e4735")
const C_BASEBOARD_BG := Color("#1c1510")

const C_FLOOR_A := Color("#3a322b")
const C_FLOOR_B := Color("#352d27")
const C_FLOOR_C := Color("#3f362e")
const C_FLOOR_GRAIN := Color("#54483d")
const C_RUG_BG := Color("#472a2a")
const C_RUG_TRIM := Color("#c79a52")
const C_RUG_INNER := Color("#593535")

const C_BOARD_FRAME := Color("#6e4c2e")
const C_BOARD_BG := Color("#19382e")
const C_BOARD_ALT := Color("#1e4236")
const C_CHALK := Color("#eef3e8")
const C_CHALK_GOLD := Color("#f5d06f")
const C_CHALK_CYAN := Color("#7be8de")

const C_COUNTER_TOP := Color("#7a5434")
const C_COUNTER_FRONT := Color("#543821")
const C_COUNTER_BASE := Color("#362314")
const C_BRASS := Color("#e8be63")
const C_CYAN := Color("#5ef2e6")

var _cells: Array = []   # [Vector2(px, py), ch, fg, bg]
var _time: float = 0.0
var _room_cam: Camera2D = null

func _ready() -> void:
	z_index = -5
	_bake_room()
	_room_cam = Camera2D.new()
	_room_cam.name = "RoomCamera"
	_room_cam.position = Vector2(480.0, 360.0)
	add_child(_room_cam)
	_room_cam.make_current()
	queue_redraw()

func _exit_tree() -> void:
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p != null:
		var pcam := p.get_node_or_null("Camera") as Camera2D
		if pcam != null:
			pcam.make_current()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := (c + 311) * 374761393 + (r + 197) * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

func _bake_room() -> void:
	_cells.clear()
	for r in range(ROWS):
		var py := ORIGIN.y + float(r) * CELL_H
		for c in range(COLS):
			var px := ORIGIN.x + float(c) * CELL_W
			var h := _h2(c, r)

			# 外框厚墙顶面（北/西/东/南切面）
			if r == 0:
				_cells.append([Vector2(px, py), "▀" if c > 0 and c < COLS - 1 else "█", C_WALL_TOP_FG, C_WALL_TOP_BG])
				continue
			if c == 0 or c == COLS - 1:
				var ch_s := "║" if r < ROWS - 1 else "▄"
				_cells.append([Vector2(px, py), ch_s, C_WALL_TOP_FG.darkened(0.25), C_WALL_TOP_BG.darkened(0.18)])
				continue
			if r == ROWS - 1:
				# 唯一南门开口（col 27..38）
				if c >= 27 and c <= 38:
					_cells.append([Vector2(px, py), "▒", C_CYAN.darkened(0.18), Color("#1b3a3e")])
				else:
					_cells.append([Vector2(px, py), "▄", C_WALL_TOP_FG.darkened(0.32), C_WALL_TOP_BG.darkened(0.25)])
				continue

			# 北墙 3/4 立面（row 1..5）：顶部灰泥 + 壁柱 + 木质护墙板 + 踢脚线
			if r >= 1 and r <= 5:
				var is_pilaster := (c == 1 or c == 12 or c == 53 or c == COLS - 2)
				if r <= 3:
					var bg_w := C_WALL_UPPER_ALT if is_pilaster else C_WALL_UPPER_BG
					var ch_w := "║" if is_pilaster else ("░" if (h % 9 == 0) else " ")
					_cells.append([Vector2(px, py), ch_w, C_WALL_UPPER_FG, bg_w])
				elif r == 4:
					var ch_m := "╬" if is_pilaster else "═"
					_cells.append([Vector2(px, py), ch_m, C_WAINSCOT_FG, C_WAINSCOT_BG])
				else:
					var ch_b := "║" if is_pilaster else ("│" if c % 3 == 0 else " ")
					_cells.append([Vector2(px, py), ch_b, C_WAINSCOT_FG.darkened(0.2), C_BASEBOARD_BG])
				continue

			# 室内橡木条纹地板（row 6..28）
			var plank_shift := (r % 2) * 3
			var is_seam := ((c + plank_shift) % 6 == 0)
			var bg_f := C_FLOOR_A if ((c + r) % 2 == 0) else C_FLOOR_B
			if h % 7 == 0:
				bg_f = C_FLOOR_C
			var ch_f := "│" if is_seam else ("·" if (h % 17 == 0) else " ")
			var fg_f := C_FLOOR_GRAIN if is_seam else C_FLOOR_GRAIN.darkened(0.15)

			# 北墙脚落地投影（row 6）与东西墙侧影（c==1, c==COLS-2）
			if r == 6:
				bg_f = bg_f.darkened(0.32)
				ch_f = "░" if c % 2 == 0 else " "
			elif c == 1 or c == COLS - 2:
				bg_f = bg_f.darkened(0.20)

			# 柜台前与南门间的温暖暗红编织地毯（col 22..43, row 18..26）
			if c >= 22 and c <= 43 and r >= 18 and r <= 26:
				var on_edge := (c == 22 or c == 43 or r == 18 or r == 26)
				if on_edge:
					bg_f = C_RUG_BG
					fg_f = C_RUG_TRIM
					if (c == 22 or c == 43) and (r == 18 or r == 26):
						ch_f = "◆"
					elif r == 18 or r == 26:
						ch_f = "═"
					else:
						ch_f = "║"
				else:
					bg_f = C_RUG_INNER if ((c + r) % 2 == 0) else C_RUG_BG
					fg_f = C_RUG_TRIM.darkened(0.38)
					ch_f = "·" if (c % 2 == 0 and r % 2 == 0) else " "
			# 南门青光迎宾地垫（col 28..37, row 27..28）
			elif c >= 28 and c <= 37 and r >= 27 and r <= 28:
				bg_f = Color("#203a40")
				fg_f = C_CYAN.darkened(0.25)
				ch_f = "─" if r == 27 else "░"

			_cells.append([Vector2(px, py), ch_f, fg_f, bg_f])

func _cell_rect(c: int, r: int, cw: int, ch: int) -> Rect2:
	return Rect2(ORIGIN.x + float(c) * CELL_W, ORIGIN.y + float(r) * CELL_H, float(cw) * CELL_W, float(ch) * CELL_H)

func _draw() -> void:
	var f := NpcVisual._font()
	var pulse := 0.5 + 0.5 * sin(_time * 2.2)
	var blink := fmod(_time, 3.8) > 3.65

	# 1. 室外暗幕 + 逐格地板与墙体
	draw_rect(Rect2(-600.0, -400.0, 2200.0, 1520.0), C_VOID, true)
	for item in _cells:
		var pos: Vector2 = item[0]
		var ch: String = item[1]
		var fg: Color = item[2]
		var bg: Color = item[3]
		draw_rect(Rect2(pos, Vector2(CELL_W, CELL_H)), bg, true)
		if ch != "" and ch != " ":
			draw_string(f, pos + Vector2(1.0, CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fg)

	# 2. 北墙顶部两盏暖白吊灯 + 室内柔和下照光锥（严格限定在室内，不溢出北墙外）
	for lx_c in [17, 45]:
		var lr := _cell_rect(lx_c, 0, 6, 1)
		var lcx := lr.get_center().x
		var ly0 := ORIGIN.y + CELL_H
		draw_rect(Rect2(lr.position + Vector2(6.0, 12.0), Vector2(lr.size.x - 12.0, 5.0)), Color("#fff3cf"), true)
		for step in range(3):
			var spread := 42.0 + float(step) * 32.0
			var h_cone := 95.0 + float(step) * 42.0
			var poly := PackedVector2Array([
				Vector2(lcx - 24.0, ly0),
				Vector2(lcx + 24.0, ly0),
				Vector2(lcx + spread, ly0 + h_cone),
				Vector2(lcx - spread, ly0 + h_cone),
			])
			draw_colored_polygon(poly, Color(1.0, 0.89, 0.62, 0.032 + 0.008 * pulse))

	# 3. 北墙中央 3/4 精绘墨绿大黑板（col 14..51, row 1..5，木框 + 粉笔槽 + 公式）
	var bb := _cell_rect(14, 1, 38, 4)
	draw_rect(Rect2(bb.position + Vector2(3.0, 5.0), bb.size), Color(0.0, 0.0, 0.0, 0.35), true)
	draw_rect(bb, C_BOARD_FRAME, true)
	var bb_in := bb.grow(-4.0)
	draw_rect(bb_in, C_BOARD_BG, true)
	# 细微粉笔擦拭竖纹
	for k in range(1, 7):
		var sx := bb_in.position.x + bb_in.size.x * float(k) / 7.0
		draw_line(Vector2(sx, bb_in.position.y + 2.0), Vector2(sx, bb_in.end.y - 2.0), C_BOARD_ALT, 8.0)
	# 黑板下沿粉笔槽 + 彩色粉笔 + 黑板擦
	draw_rect(Rect2(bb.position.x + 8.0, bb.end.y - 4.0, bb.size.x - 16.0, 6.0), C_BOARD_FRAME.lightened(0.18), true)
	draw_rect(Rect2(bb.position.x + 42.0, bb.end.y - 5.0, 16.0, 3.0), C_CHALK, true)
	draw_rect(Rect2(bb.position.x + 64.0, bb.end.y - 5.0, 12.0, 3.0), C_CHALK_GOLD, true)
	draw_rect(Rect2(bb.end.x - 56.0, bb.end.y - 7.0, 26.0, 6.0), Color("#3b2a1e"), true)
	# 黑板手写物理公式与质心小点
	draw_string(f, bb_in.position + Vector2(14.0, 20.0), "★ 质 心    r_c = Σ m_i r_i / Σ m_i", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_CHALK_GOLD)
	draw_string(f, bb_in.position + Vector2(14.0, 41.0), "ΣF = M·a_c    仅售碎片 · 函数自取", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, C_CHALK)
	# 右侧小质心图示（三个质点连线指向中心高亮质心点）
	var d_c := Vector2(bb_in.end.x - 64.0, bb_in.get_center().y)
	var pts := [d_c + Vector2(-34.0, -14.0), d_c + Vector2(30.0, -10.0), d_c + Vector2(-8.0, 18.0)]
	for pt in pts:
		draw_line(pt, d_c, Color(0.48, 0.91, 0.87, 0.45), 1.2)
		draw_circle(pt, 3.0, C_CHALK)
	draw_circle(d_c, 4.2 + 1.0 * pulse, C_CHALK_GOLD)

	# 4. 北墙两侧软木布告栏（col 3..11 和 col 54..62，row 1..4）
	_draw_bulletin(f, _cell_rect(3, 1, 8, 3), "守则", "先找质心", C_CHALK_GOLD)
	_draw_bulletin(f, _cell_rect(55, 1, 8, 3), "价目", "卷换碎片", Color("#f28b82"))

	# 5. 柜台后店员（站在柜台后，带呼吸微动、眼镜反光、眨眼）
	var clk := Vector2(ORIGIN.x + 33.0 * CELL_W, ORIGIN.y + 10.6 * CELL_H + sin(_time * 2.4) * 1.2)
	draw_rect(Rect2(clk + Vector2(-18.0, 6.0), Vector2(36.0, 22.0)), Color("#293b52"), true)
	draw_rect(Rect2(clk + Vector2(-18.0, 6.0), Vector2(36.0, 22.0)), Color("#5c7fa6"), false, 1.4)
	draw_circle(clk + Vector2(0.0, -6.0), 13.0, Color("#efe2cc"))
	draw_arc(clk + Vector2(0.0, -6.0), 13.0, 0.0, TAU, 24, Color("#4a3a2c"), 1.5)
	# 细框眼镜 + 眼睛
	draw_rect(Rect2(clk + Vector2(-10.0, -10.0), Vector2(8.0, 6.0)), Color("#343c4a"), false, 1.2)
	draw_rect(Rect2(clk + Vector2(2.0, -10.0), Vector2(8.0, 6.0)), Color("#343c4a"), false, 1.2)
	draw_line(clk + Vector2(-2.0, -7.0), clk + Vector2(2.0, -7.0), Color("#343c4a"), 1.2)
	if blink:
		draw_line(clk + Vector2(-8.0, -7.0), clk + Vector2(-4.0, -7.0), Color("#1e232c"), 1.6)
		draw_line(clk + Vector2(4.0, -7.0), clk + Vector2(8.0, -7.0), Color("#1e232c"), 1.6)
	else:
		draw_circle(clk + Vector2(-6.0, -7.0), 1.6, Color("#1e232c"))
		draw_circle(clk + Vector2(6.0, -7.0), 1.6, Color("#1e232c"))
	# 柜台后暖黄立牌
	var sign_r := Rect2(clk + Vector2(26.0, -16.0), Vector2(118.0, 22.0))
	draw_rect(sign_r, Color(0.10, 0.12, 0.18, 0.86), true)
	draw_rect(sign_r, C_BRASS, false, 1.2)
	draw_string(f, sign_r.position + Vector2(10.0, 15.0), "质心 · 现称碎片", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_CHALK_GOLD)

	# 6. 3/4 俯视木质柜台（严格对齐 CounterCollider: center (480, 334), size (340, 68)）
	var cnt := Rect2(310.0, 300.0, 340.0, 68.0)
	draw_rect(Rect2(cnt.position + Vector2(4.0, 6.0), cnt.size), Color(0.0, 0.0, 0.0, 0.34), true)
	# 顶面台板
	draw_rect(Rect2(cnt.position, Vector2(cnt.size.x, 30.0)), C_COUNTER_TOP, true)
	draw_rect(Rect2(cnt.position, Vector2(cnt.size.x, 30.0)), C_BRASS.darkened(0.25), false, 1.5)
	# 正面木纹立面 + 镶板装饰 + 踢脚线
	draw_rect(Rect2(cnt.position.x, cnt.position.y + 30.0, cnt.size.x, 28.0), C_COUNTER_FRONT, true)
	for pi in range(4):
		var pr := Rect2(cnt.position.x + 12.0 + float(pi) * 80.0, cnt.position.y + 35.0, 72.0, 18.0)
		draw_rect(pr, C_COUNTER_BASE.lightened(0.08), true)
		draw_rect(pr, C_COUNTER_TOP.darkened(0.18), false, 1.2)
	draw_rect(Rect2(cnt.position.x, cnt.position.y + 58.0, cnt.size.x, 10.0), C_COUNTER_BASE, true)
	# 柜台台面物件：左黄铜天平、中「质心」铜牌、右四只发光力学碎片玻璃罐
	var sc_c := Vector2(cnt.position.x + 56.0, cnt.position.y + 16.0)
	draw_line(sc_c + Vector2(0.0, 8.0), sc_c + Vector2(0.0, -10.0), C_BRASS, 2.0)
	var tilt := sin(_time * 1.8) * 3.0
	draw_line(sc_c + Vector2(-18.0, -6.0 + tilt), sc_c + Vector2(18.0, -6.0 - tilt), C_BRASS, 1.8)
	draw_arc(sc_c + Vector2(-18.0, 1.0 + tilt), 6.0, 0.0, PI, 12, C_BRASS, 1.4)
	draw_arc(sc_c + Vector2(18.0, 1.0 - tilt), 6.0, 0.0, PI, 12, C_BRASS, 1.4)
	# 中央铜铭牌
	draw_rect(Rect2(cnt.get_center().x - 38.0, cnt.position.y + 6.0, 76.0, 18.0), Color("#261a10"), true)
	draw_rect(Rect2(cnt.get_center().x - 38.0, cnt.position.y + 6.0, 76.0, 18.0), C_BRASS, false, 1.2)
	draw_string(f, Vector2(cnt.get_center().x - 28.0, cnt.position.y + 19.0), "质 心 台", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_CHALK_GOLD)
	# 右侧 4 只碎片玻璃罐（阻尼青、张力紫、冲量橙、谐振绿）
	var jar_cols := [Color("#5ef2e6"), Color("#c792ea"), Color("#ff9d57"), Color("#7cf0b0")]
	for ji in range(4):
		var jx := cnt.end.x - 102.0 + float(ji) * 24.0
		var jy := cnt.position.y + 14.0
		draw_rect(Rect2(jx - 6.0, jy - 9.0, 12.0, 15.0), Color(0.14, 0.18, 0.24, 0.85), true)
		draw_circle(Vector2(jx, jy), 3.4, jar_cols[ji] * Color(1, 1, 1, 0.72 + 0.28 * pulse))
		draw_rect(Rect2(jx - 6.0, jy - 9.0, 12.0, 15.0), Color(0.82, 0.88, 0.94, 0.55), false, 1.0)
		draw_rect(Rect2(jx - 5.0, jy - 12.0, 10.0, 3.0), C_BRASS, true)

	# 7. 左侧实验桌 + 实时微摆单摆教具 + 散落草稿 + 两张圆凳（col 3..11, row 11..21）
	var desk := _cell_rect(3, 12, 8, 6)
	draw_rect(Rect2(desk.position + Vector2(4.0, 5.0), desk.size), Color(0.0, 0.0, 0.0, 0.30), true)
	draw_rect(desk, Color("#634730"), true)
	draw_rect(Rect2(desk.position.x, desk.end.y - 16.0, desk.size.x, 16.0), Color("#422e1f"), true)
	draw_rect(desk, Color("#8a6849"), false, 1.4)
	# 动态小单摆支架
	var p_top := Vector2(desk.get_center().x - 12.0, desk.position.y + 18.0)
	draw_line(p_top + Vector2(-18.0, 0.0), p_top + Vector2(18.0, 0.0), C_BRASS, 2.2)
	draw_line(p_top + Vector2(-18.0, 0.0), p_top + Vector2(-18.0, 44.0), Color("#7a7066"), 2.0)
	draw_line(p_top + Vector2(18.0, 0.0), p_top + Vector2(18.0, 44.0), Color("#7a7066"), 2.0)
	var p_ang := sin(_time * 2.6) * 0.38
	var p_bob := p_top + Vector2(sin(p_ang) * 32.0, cos(p_ang) * 32.0)
	draw_line(p_top, p_bob, C_CHALK, 1.4)
	draw_circle(p_bob, 5.0, C_BRASS)
	# 桌角草稿纸
	draw_rect(Rect2(desk.end.x - 28.0, desk.position.y + 26.0, 18.0, 22.0), Color("#e6dfd0"), true)
	draw_line(Vector2(desk.end.x - 24.0, desk.position.y + 33.0), Vector2(desk.end.x - 14.0, desk.position.y + 33.0), Color("#5c6573"), 1.0)
	draw_line(Vector2(desk.end.x - 24.0, desk.position.y + 39.0), Vector2(desk.end.x - 16.0, desk.position.y + 39.0), Color("#5c6573"), 1.0)
	# 两张木圆凳
	for sy in [desk.end.y + 22.0, desk.end.y + 58.0]:
		draw_circle(Vector2(desk.get_center().x + 2.0, sy + 3.0), 14.0, Color(0.0, 0.0, 0.0, 0.28))
		draw_circle(Vector2(desk.get_center().x, sy), 13.0, Color("#735134"))
		draw_arc(Vector2(desk.get_center().x, sy), 13.0, 0.0, TAU, 20, Color("#a8825c"), 1.5)

	# 8. 右侧 3/4 高大实木书架（严格对齐 ShelfCollider: center (813, 374), size (82, 300)）
	var sh := Rect2(772.0, 224.0, 82.0, 300.0)
	draw_rect(Rect2(sh.position + Vector2(-4.0, 6.0), sh.size), Color(0.0, 0.0, 0.0, 0.34), true)
	draw_rect(sh, Color("#523620"), true)
	draw_rect(sh, Color("#8a623f"), false, 1.8)
	# 3 层书籍格（分别对齐程稼夫 y=270、舒幼生 y=370、朗道 y=464）
	var shelves := [
		{"y": 236.0, "label": "程·力", "cols": [Color("#2d63a8"), Color("#3976c4"), Color("#24528a"), Color("#4a82cc")]},
		{"y": 332.0, "label": "舒·力", "cols": [Color("#247a52"), Color("#2f9464"), Color("#1e6644"), Color("#3da674")]},
		{"y": 428.0, "label": "朗 道", "cols": [Color("#434b5c"), Color("#566075"), Color("#323845")]},
	]
	for sl in shelves:
		var sy: float = sl["y"]
		var bay := Rect2(sh.position.x + 8.0, sy, sh.size.x - 16.0, 76.0)
		draw_rect(bay, Color("#24170e"), true)
		var cols: Array = sl["cols"]
		var bx := bay.position.x + 5.0
		for bi in range(cols.size()):
			var bw := 10.0 if cols.size() == 4 else (7.0 if bi == 1 else 12.0)
			var bh := 46.0 - float(bi % 2) * 5.0
			draw_rect(Rect2(bx, bay.end.y - bh - 4.0, bw, bh), cols[bi], true)
			draw_rect(Rect2(bx, bay.end.y - bh - 4.0, bw, bh), Color(1, 1, 1, 0.16), false, 1.0)
			bx += bw + 3.0
		draw_string(f, Vector2(bay.position.x + 12.0, bay.position.y + 14.0), String(sl["label"]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, C_CHALK_GOLD)
		# 木隔板
		draw_rect(Rect2(sh.position.x + 4.0, bay.end.y, sh.size.x - 8.0, 6.0), Color("#785233"), true)

	# 书架旁小盆栽（左下角）
	var pot := Vector2(746.0, 526.0)
	draw_circle(pot + Vector2(2.0, 8.0), 14.0, Color(0.0, 0.0, 0.0, 0.28))
	draw_rect(Rect2(pot + Vector2(-10.0, 0.0), Vector2(20.0, 14.0)), Color("#8c4a2b"), true)
	for la in [-0.7, -0.25, 0.25, 0.7]:
		var tip := pot + Vector2(sin(la) * 18.0, -14.0 - cos(la) * 6.0)
		draw_line(pot, tip, Color("#3da368"), 3.2)
		draw_circle(tip, 4.0, Color("#57c482"))

	# 9. 唯一南门玻璃门槛光晕（柔和冷青光漫入室内，呼应室外）
	var door_c := Vector2(ORIGIN.x + 33.0 * CELL_W, ORIGIN.y + float(ROWS - 1) * CELL_H)
	draw_rect(Rect2(door_c.x - 72.0, door_c.y - 4.0, 144.0, 18.0), Color(0.37, 0.95, 0.90, 0.20 + 0.06 * pulse), true)
	draw_line(Vector2(door_c.x - 72.0, door_c.y), Vector2(door_c.x + 72.0, door_c.y), C_CYAN, 2.0)

func _draw_bulletin(f: Font, r: Rect2, head: String, sub: String, hcol: Color) -> void:
	draw_rect(Rect2(r.position + Vector2(2.0, 3.0), r.size), Color(0.0, 0.0, 0.0, 0.30), true)
	draw_rect(r, Color("#6e4c2e"), true)
	var inner := r.grow(-3.0)
	draw_rect(inner, Color("#3d2d20"), true)
	# 钉在软木板上的浅纸条 + 红图钉
	var paper := inner.grow(-4.0)
	draw_rect(paper, Color("#e8e0cf"), true)
	draw_circle(Vector2(paper.get_center().x, paper.position.y + 4.0), 2.5, Color("#d14949"))
	draw_string(f, paper.position + Vector2(18.0, 17.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hcol.darkened(0.35))
	draw_string(f, paper.position + Vector2(10.0, 33.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#242830"))
