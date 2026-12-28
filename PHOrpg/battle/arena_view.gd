class_name ArenaView
extends Node2D
## 战场可视（参考《三角符文》可读性方案）：
##   1. 外围：低对比缓慢斜向滚动的深靛坐标网格（压住大地图字符干扰，保留空间氛围）
##   2. 盒内：96% 不透明深靛黑纯底 + 极淡参考十字，彻底隔绝大地图字符穿帮，确保弹幕与活体 NPC 100% 清晰
##   3. 边框：外微光 + 锐利亮框 + 四角卡标 + 行动碎片 (#)

const GRID_STEP := 48.0
const GRID_SPEED := Vector2(14.0, 10.0)
const GRID_COLOR := Color(0.32, 0.42, 0.72, 0.14)
const BOX_FILL := Color(0.022, 0.024, 0.062, 0.96)
const BOX_GLOW := Color(0.369, 0.949, 0.902, 0.18)
const BOX_BORDER := Color(0.68, 0.82, 0.98, 0.95)
const BOX_CORNER := Color(0.369, 0.949, 0.902, 0.95)
const INNER_AXIS := Color(0.45, 0.56, 0.82, 0.06)

var session: BattleSession
var arena: Rect2 = Rect2(190.0, 140.0, 900.0, 460.0)
var _grid_offset: Vector2 = Vector2.ZERO
## 菜单关闭后恢复战斗前的倒计时预告（1.0 -> 0.0；<= 0 不显示）
var _resume_ratio: float = 0.0
var _resume_focus: Vector2 = Vector2.ZERO
## 独立的顶层绘制子节点 (z_index=12)，确保 # 行动碎片与聚焦环永远画在 NpcVisual(2) 与 Bullets(5) 之上、Menu(50) 之下
var _overlay: Node2D = null

func _ready() -> void:
	_ensure_overlay()

func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = Node2D.new()
	_overlay.name = "FragmentOverlay"
	_overlay.z_index = 12
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

func _redraw_all() -> void:
	queue_redraw()
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_redraw()

func set_arena(r: Rect2) -> void:
	arena = r
	_redraw_all()

func set_session(s: BattleSession) -> void:
	session = s
	_ensure_overlay()
	_redraw_all()

func set_resume_cue(ratio: float, focus_pos: Vector2) -> void:
	_resume_ratio = clampf(ratio, 0.0, 1.0)
	_resume_focus = focus_pos
	_redraw_all()

func _process(delta: float) -> void:
	_grid_offset.x = fposmod(_grid_offset.x + GRID_SPEED.x * delta, GRID_STEP)
	_grid_offset.y = fposmod(_grid_offset.y + GRID_SPEED.y * delta, GRID_STEP)
	_redraw_all()

func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)

	# 1) 外围三角符文式缓慢斜向滚动网格（低对比，零干扰）
	var x := _grid_offset.x - GRID_STEP
	while x <= vp.x + GRID_STEP:
		draw_line(Vector2(x, 0.0), Vector2(x, vp.y), GRID_COLOR, 1.0)
		x += GRID_STEP
	var y := _grid_offset.y - GRID_STEP
	while y <= vp.y + GRID_STEP:
		draw_line(Vector2(0.0, y), Vector2(vp.x, y), GRID_COLOR, 1.0)
		y += GRID_STEP

	# 2) 战场盒内：高不透明深色纯底，彻底隔绝底层大地图 ASCII 树字符干扰
	draw_rect(arena, BOX_FILL, true)
	var center := arena.get_center()
	draw_line(Vector2(arena.position.x + 12.0, center.y), Vector2(arena.end.x - 12.0, center.y), INNER_AXIS, 1.0)
	draw_line(Vector2(center.x, arena.position.y + 12.0), Vector2(center.x, arena.end.y - 12.0), INNER_AXIS, 1.0)

	# 3) 外微光 + 锐利主边框 + 四角卡标
	draw_rect(arena.grow(2.0), BOX_GLOW, false, 5.0)
	draw_rect(arena, BOX_BORDER, false, 2.5)
	var tick := 12.0
	var p0 := arena.position
	var p1 := arena.end
	draw_line(p0, p0 + Vector2(tick, 0.0), BOX_CORNER, 3.0)
	draw_line(p0, p0 + Vector2(0.0, tick), BOX_CORNER, 3.0)
	draw_line(Vector2(p1.x, p0.y), Vector2(p1.x - tick, p0.y), BOX_CORNER, 3.0)
	draw_line(Vector2(p1.x, p0.y), Vector2(p1.x, p0.y + tick), BOX_CORNER, 3.0)
	draw_line(Vector2(p0.x, p1.y), Vector2(p0.x + tick, p1.y), BOX_CORNER, 3.0)
	draw_line(Vector2(p0.x, p1.y), Vector2(p0.x, p1.y - tick), BOX_CORNER, 3.0)
	draw_line(p1, p1 - Vector2(tick, 0.0), BOX_CORNER, 3.0)
	draw_line(p1, p1 - Vector2(0.0, tick), BOX_CORNER, 3.0)

func _draw_overlay() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	if session != null:
		var fnt := NpcVisual._font()
		for f in session.fragments:
			if f.taken or f.is_expired():
				continue
			var lr: float = f.life_ratio()
			var c := Color(1.0, 0.85, 0.30)
			if lr < 0.25:
				c = c.lerp(Color(1.0, 0.42, 0.45), 0.45 + 0.35 * sin(f.age * 16.0))
			if f.age < 0.35:
				var pt: float = f.age / 0.35
				_overlay.draw_arc(f.pos, f.radius + pt * 22.0, 0.0, TAU, 24, Color(c.r, c.g, c.b, (1.0 - pt) * 0.75), 1.8)
			_overlay.draw_circle(f.pos, f.radius, Color(c.r, c.g, c.b, 0.24))
			_overlay.draw_arc(f.pos, f.radius, 0.0, TAU, 24, Color(c.r, c.g, c.b, 0.36), 1.4)
			_overlay.draw_arc(f.pos, f.radius, -PI * 0.5, -PI * 0.5 + TAU * lr, 24, c, 2.6)
			var fs := maxi(int(round(22.0 * (f.radius / 14.0))), 16)
			var glyph_size := fnt.get_char_size(f.ch.unicode_at(0), fs)
			var off := Vector2(-glyph_size.x * 0.5, glyph_size.y * 0.34)
			_overlay.draw_char_outline(fnt, f.pos + off, f.ch, fs, 3, Color(c.r, c.g, c.b, 0.92))
			_overlay.draw_char(fnt, f.pos + off, f.ch, fs, c.lerp(Color.WHITE, 0.7))

	# 4) 菜单关闭后的恢复缓冲环（参考《三角符文》行动结算 -> 聚焦恢复预告）
	if _resume_ratio > 0.001:
		var r_shrink := 16.0 + _resume_ratio * 46.0
		var cyan := Color(0.369, 0.949, 0.902, 0.85)
		var gold := Color(1.0, 0.80, 0.34, 0.92)
		_overlay.draw_arc(_resume_focus, r_shrink, 0.0, TAU, 36, Color(cyan.r, cyan.g, cyan.b, 0.35 + (1.0 - _resume_ratio) * 0.55), 2.0)
		_overlay.draw_arc(_resume_focus, 20.0, -PI * 0.5, -PI * 0.5 + TAU * _resume_ratio, 32, gold, 2.5)
