class_name AsciiTopDownCanvas
extends RefCounted
## 第 1 章 Top-Down 3/4 俯视字符画统一绘制基类（12×18 标准字符格 + 3/4 立体立面 + 防闪烁同色底遮罩）。
##
## 遵循 Undertale / Deltarune 3/4 斜投影规范 + PHO 字符画工艺：
##   1. 所有可行走平台南侧悬空边缘自动带「亮顶棱 + 3 格(54px) 垂直钢架/岩壁立面 + 底部投影」；
##   2. 所有竖立障碍/挡墙/家具均拆为「顶面(亮) + 正面立面(中暗纹理) + 地面投影(暗)」；
##   3. 所有字符下均铺实心同色底遮罩，杜绝移动闪烁与空缝。

const CELL_W := 12.0
const CELL_H := 18.0

## 按 12×18 网格在指定矩形内铺设字符纹理（带底色遮罩）
static func fill_ascii_rect(
	ci: CanvasItem, f: Font, rect: Rect2,
	bg_col: Color, glyph_col: Color,
	pattern_rows: Array[String], fsize: int = 14
) -> void:
	ci.draw_rect(rect, bg_col, true)
	if pattern_rows.is_empty():
		return
	var pr_count := pattern_rows.size()
	var c0 := int(floor(rect.position.x / CELL_W))
	var c1 := int(ceil(rect.end.x / CELL_W))
	var r0 := int(floor(rect.position.y / CELL_H))
	var r1 := int(ceil(rect.end.y / CELL_H))
	for r in range(r0, r1):
		var py := float(r) * CELL_H
		if py < rect.position.y - 2.0 or py + CELL_H > rect.end.y + 4.0:
			continue
		var pat: String = pattern_rows[posmod(r, pr_count)]
		var plen := pat.length()
		if plen <= 0:
			continue
		for c in range(c0, c1):
			var px := float(c) * CELL_W
			if px < rect.position.x - 1.0 or px + CELL_W > rect.end.x + 2.0:
				continue
			var ch := pat.substr(posmod(c, plen), 1)
			if ch == " ":
				continue
			ci.draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, glyph_col)

## 绘制一组拼接平台的 3/4 俯视立体结构（自动合并无内缝 + 南缘 54px 立体侧壁立面 + 顶面字符砖纹）
static func draw_34_decks(
	ci: CanvasItem, f: Font, decks: Array,
	col_floor: Color, col_floor_glyph: Color, col_lip: Color,
	col_cliff_bg: Color, col_cliff_glyph: Color,
	cliff_h: float = 54.0,
	floor_pattern: Array[String] = ["·   ", "  + ", "·   ", "    "],
	cliff_pattern: Array[String] = ["╠═╬═", "║░║▓", "╩═╩═"]
) -> void:
	# 1) 先画每块平台下方 54px 的 3/4 垂直悬崖/钢桁架立面 + 底部深影（后续实心台面会自动盖住内部重叠的立面！）
	for dv in decks:
		var r: Rect2 = dv
		var cliff := Rect2(r.position.x, r.end.y, r.size.x, cliff_h)
		ci.draw_rect(Rect2(cliff.position + Vector2(0.0, cliff_h), Vector2(cliff.size.x, 18.0)), Color(0.0, 0.0, 0.0, 0.36), true)
		fill_ascii_rect(ci, f, cliff, col_cliff_bg, col_cliff_glyph, cliff_pattern, 13)
		ci.draw_line(Vector2(cliff.position.x, cliff.end.y), Vector2(cliff.end.x, cliff.end.y), Color(0.04, 0.06, 0.12, 0.9), 2.0)

	# 2) 外扩 2px 亮青/暖石顶棱外框（实心铺底层，后续台面盖掉内部拼缝）
	for dv in decks:
		var r: Rect2 = dv
		ci.draw_rect(r.grow(2.0), col_lip, true)

	# 3) 实心同色台面底遮罩（盖住内部所有立面与拼缝，形成浑然一体的多边形轮廓）
	for dv in decks:
		var r: Rect2 = dv
		ci.draw_rect(r, col_floor, true)

	# 4) 台面字符地砖纹理（防空洞、低对比不刺眼）
	for dv in decks:
		var r: Rect2 = dv
		fill_ascii_rect(ci, f, r.grow(-4.0), Color(0, 0, 0, 0), col_floor_glyph, floor_pattern, 13)

## 绘制 3/4 俯视竖立墙体/防风挡墙（顶面 cap + 垂直正面立面 front + 地面接触阴影）
static func draw_34_wall(
	ci: CanvasItem, f: Font, rect: Rect2,
	col_top: Color, col_top_edge: Color,
	col_front_bg: Color, col_front_glyph: Color,
	front_h: float = 36.0,
	front_pattern: Array[String] = ["║▓║░", "╠═╬═"]
) -> void:
	var h_front := minf(front_h, rect.size.y * 0.65)
	var top_rect := Rect2(rect.position, Vector2(rect.size.x, rect.size.y - h_front))
	var front_rect := Rect2(Vector2(rect.position.x, rect.end.y - h_front), Vector2(rect.size.x, h_front))
	# 地面投影（南侧延伸 14px）
	ci.draw_rect(Rect2(rect.position.x + 4.0, rect.end.y, rect.size.x, 14.0), Color(0.0, 0.0, 0.0, 0.42), true)
	# 垂直正面立面（字符砖/钢纹）
	fill_ascii_rect(ci, f, front_rect, col_front_bg, col_front_glyph, front_pattern, 13)
	ci.draw_rect(front_rect, Color(0.06, 0.09, 0.16, 0.85), false, 1.4)
	# 顶部受光面（3/4 顶盖）
	ci.draw_rect(top_rect, col_top, true)
	ci.draw_rect(top_rect, col_top_edge, false, 1.6)
	ci.draw_line(
		Vector2(top_rect.position.x + 2.0, top_rect.end.y - 1.0),
		Vector2(top_rect.end.x - 2.0, top_rect.end.y - 1.0),
		col_top_edge.lerp(Color.WHITE, 0.35), 1.8
	)

## 绘制北侧铁艺/测绘栏杆（纯字符 ╤═╤═╤）
static func draw_north_railing(ci: CanvasItem, f: Font, x0: float, x1: float, y: float, col: Color) -> void:
	var x := x0
	var idx := 0
	while x < x1 - 6.0:
		var ch := "╤" if (idx % 4 == 0) else "═"
		ci.draw_string(f, Vector2(x, y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		if idx % 4 == 0:
			ci.draw_string(f, Vector2(x, y + 12.0), "│", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(col.r, col.g, col.b, 0.55))
		x += CELL_W
		idx += 1

## 绘制 3/4 字符传送门拱框（青色发光字符门）
static func draw_ascii_portal(ci: CanvasItem, f: Font, rect: Rect2, label: String, col: Color, pulse: float) -> void:
	ci.draw_rect(rect, Color(col.r, col.g, col.b, 0.10 + 0.08 * pulse), true)
	ci.draw_rect(rect, col, false, 1.8)
	var cx := rect.get_center().x
	var cy := rect.get_center().y
	var sym := "◈"
	var sw := f.get_string_size(sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	ci.draw_string(f, Vector2(cx - sw * 0.5, cy + 5.0), sym, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col.lerp(Color.WHITE, 0.25 * pulse))
	var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	ci.draw_string(f, Vector2(cx - lw * 0.5, rect.position.y - 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
