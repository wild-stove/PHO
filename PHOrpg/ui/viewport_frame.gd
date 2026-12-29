class_name ViewportFrame
extends CanvasLayer
## 固定游戏主显示比例为 16:9（1280×720），居中排布所有 CanvasLayer，
## 并在宽屏（左右）或窄屏（上下）多出来的区域用对称主题装饰完全遮罩填充。
##
## 跨章节切换：替换 chapter_label / side_glyphs / accent_color 即可切换外框主题。

const GAME_SIZE := Vector2(1280.0, 720.0)

@export var chapter_label: String = "LV.0  高树"
@export var side_glyphs: Array[String] = ["∫", "∂", "Σ", "∇", "∞", "π", "θ", "ε", "δ", "∮", "i", "∏"]
@export var bg_color: Color = Color("070a14")
@export var grid_color: Color = Color(0.24, 0.38, 0.56, 0.14)
@export var frame_color: Color = Color(0.42, 0.78, 0.92, 0.65)
@export var glyph_color: Color = Color(0.45, 0.72, 0.90, 0.24)

var _drawer: Control = null
var _last_vp_size: Vector2 = Vector2.ZERO
var _origin: Vector2 = Vector2.ZERO

class _BorderCanvas extends Control:
	var owner_frame: ViewportFrame

	func _draw() -> void:
		if owner_frame == null:
			return
		owner_frame.draw_decor(self)

func _ready() -> void:
	layer = 100
	_drawer = _BorderCanvas.new()
	_drawer.owner_frame = self
	_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drawer.position = Vector2.ZERO
	add_child(_drawer)
	_sync_layout(true)

func _process(_delta: float) -> void:
	_sync_layout(false)

func game_rect() -> Rect2:
	return Rect2(_origin, GAME_SIZE)

func _sync_layout(force: bool) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	if not force and vp_size.is_equal_approx(_last_vp_size):
		return
	_last_vp_size = vp_size
	_origin = Vector2(
		maxf(floor((vp_size.x - GAME_SIZE.x) * 0.5), 0.0),
		maxf(floor((vp_size.y - GAME_SIZE.y) * 0.5), 0.0))
	if _drawer != null:
		_drawer.size = vp_size
		_drawer.queue_redraw()
	# 把同级所有游戏 CanvasLayer（BattleLayer / UILayer / Cutscene / FadeLayer / BackLayer）统一居中偏移
	var host := get_parent()
	if host != null:
		for ch in host.get_children():
			if ch == self or not (ch is CanvasLayer):
				continue
			(ch as CanvasLayer).offset = _origin

func draw_decor(c: Control) -> void:
	var vp_size := c.size
	var r := Rect2(_origin, GAME_SIZE)
	var fnt := NpcVisual._font()

	# 1) 四周超出 1280×720 的对称遮罩底板
	var left_w := r.position.x
	var right_x := r.end.x
	var right_w := maxf(vp_size.x - right_x, 0.0)
	var top_h := r.position.y
	var bot_y := r.end.y
	var bot_h := maxf(vp_size.y - bot_y, 0.0)

	if left_w > 0.5:
		_draw_side_pillar(c, Rect2(0.0, 0.0, left_w, vp_size.y), true, fnt)
	if right_w > 0.5:
		_draw_side_pillar(c, Rect2(right_x, 0.0, right_w, vp_size.y), false, fnt)
	if top_h > 0.5:
		_draw_bar_strip(c, Rect2(left_w, 0.0, GAME_SIZE.x, top_h), true, fnt)
	if bot_h > 0.5:
		_draw_bar_strip(c, Rect2(left_w, bot_y, GAME_SIZE.x, bot_h), false, fnt)

	# 2) 只有在存在多出区域时才画外框边界与角标
	if left_w > 0.5 or right_w > 0.5 or top_h > 0.5 or bot_h > 0.5:
		c.draw_rect(r, Color(frame_color.r, frame_color.g, frame_color.b, 0.45), false, 2.0)
		var outer := r.grow(4.0)
		c.draw_rect(outer, Color(frame_color.r, frame_color.g, frame_color.b, 0.18), false, 1.0)
		var tick := 18.0
		var corners := [
			[r.position, Vector2(1, 0), Vector2(0, 1)],
			[Vector2(r.end.x, r.position.y), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(r.position.x, r.end.y), Vector2(1, 0), Vector2(0, -1)],
			[r.end, Vector2(-1, 0), Vector2(0, -1)],
		]
		for cn in corners:
			var p: Vector2 = cn[0]
			var dx: Vector2 = cn[1]
			var dy: Vector2 = cn[2]
			c.draw_line(p, p + dx * tick, frame_color, 3.0)
			c.draw_line(p, p + dy * tick, frame_color, 3.0)

func _draw_side_pillar(c: Control, rect: Rect2, is_left: bool, fnt: Font) -> void:
	c.draw_rect(rect, bg_color, true)
	# 对称细网格
	var step := 36.0
	var gx := rect.end.x - step if is_left else rect.position.x + step
	while (gx >= rect.position.x if is_left else gx <= rect.end.x):
		c.draw_line(Vector2(gx, rect.position.y), Vector2(gx, rect.end.y), grid_color, 1.0)
		gx += -step if is_left else step
	var gy := rect.position.y + step
	while gy < rect.end.y:
		c.draw_line(Vector2(rect.position.x, gy), Vector2(rect.end.x, gy), grid_color, 1.0)
		gy += step

	# 内侧细标尺刻度（严格左右镜像对称）
	var edge_x := rect.end.x - 10.0 if is_left else rect.position.x + 10.0
	var dir_in := -1.0 if is_left else 1.0
	c.draw_line(Vector2(edge_x, rect.position.y + 24.0), Vector2(edge_x, rect.end.y - 24.0),
		Color(frame_color.r, frame_color.g, frame_color.b, 0.28), 1.0)
	var ty := rect.position.y + 36.0
	var idx := 0
	while ty <= rect.end.y - 36.0:
		var tlen := 10.0 if (idx % 4 == 0) else 5.0
		c.draw_line(Vector2(edge_x, ty), Vector2(edge_x + dir_in * tlen, ty),
			Color(frame_color.r, frame_color.g, frame_color.b, 0.35), 1.0)
		ty += 24.0
		idx += 1

	# 宽屏足够宽时绘制对称高数符号竖列与章节徽记
	if rect.size.x >= 72.0 and not side_glyphs.is_empty():
		var cx := rect.position.x + rect.size.x * 0.5
		var count := mini(side_glyphs.size(), 9)
		var span_y := rect.size.y - 140.0
		for i in range(count):
			var sy := rect.position.y + 84.0 + (float(i) / float(maxi(count - 1, 1))) * span_y
			var ch := side_glyphs[i % side_glyphs.size()]
			var sz := 26 if (i % 3 == 0) else 19
			var gw := fnt.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
			c.draw_string(fnt, Vector2(cx - gw * 0.5, sy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, glyph_color)
		if rect.size.x >= 110.0:
			c.draw_string(fnt, Vector2(rect.position.x + 8.0, rect.end.y - 22.0), chapter_label,
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 16.0, 12, Color(frame_color.r, frame_color.g, frame_color.b, 0.45))

func _draw_bar_strip(c: Control, rect: Rect2, is_top: bool, fnt: Font) -> void:
	c.draw_rect(rect, bg_color, true)
	var step := 48.0
	var gx := rect.position.x + step
	while gx < rect.end.x:
		c.draw_line(Vector2(gx, rect.position.y), Vector2(gx, rect.end.y), grid_color, 1.0)
		gx += step
	var edge_y := rect.end.y - 8.0 if is_top else rect.position.y + 8.0
	var dir_in := -1.0 if is_top else 1.0
	c.draw_line(Vector2(rect.position.x + 24.0, edge_y), Vector2(rect.end.x - 24.0, edge_y),
		Color(frame_color.r, frame_color.g, frame_color.b, 0.28), 1.0)
	var tx := rect.position.x + 36.0
	var idx := 0
	while tx <= rect.end.x - 36.0:
		var tlen := 8.0 if (idx % 4 == 0) else 4.0
		c.draw_line(Vector2(tx, edge_y), Vector2(tx, edge_y + dir_in * tlen),
			Color(frame_color.r, frame_color.g, frame_color.b, 0.35), 1.0)
		tx += 28.0
		idx += 1
	if rect.size.y >= 46.0 and not side_glyphs.is_empty():
		var cy := rect.position.y + rect.size.y * 0.5 + 6.0
		var count := 8
		for i in range(count):
			var sx := rect.position.x + 80.0 + (float(i) / float(count - 1)) * (rect.size.x - 160.0)
			var ch := side_glyphs[i % side_glyphs.size()]
			c.draw_string(fnt, Vector2(sx - 8.0, cy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, glyph_color)
		if is_top:
			c.draw_string(fnt, Vector2(rect.position.x, cy - 1.0), chapter_label,
				HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, Color(frame_color.r, frame_color.g, frame_color.b, 0.45))
