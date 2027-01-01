class_name HealthPanel
extends Control
## 血量窗口 —— 从行动菜单里**拆出来**，战斗期间常态显示。
##
## 和菜单一样是 Win95 自绘、**可以按住标题栏拖动**（位置限制在可视区内），
## 但不参与菜单的开关：玩家躲弹幕时随时能看到双方血量。

const FACE := Color("c0c0c0")
const LIGHT := Color("ffffff")
const HILIGHT := Color("dfdfdf")
const SHADOW := Color("808080")
const DARK := Color("000000")
const TITLE_BG := Color("000080")
const TITLE_TEXT := Color("ffffff")
const TEXT := Color("000000")
const TEXT_DIM := Color("8a8a8a")
const BAR_PLAYER := Color("000080")
const BAR_ENEMY := Color("800000")

const TITLE_H := 24.0
const PAD := 6.0
const ROW_H := 20.0
const WIDTH := 360.0
const MAX_ROWS := 4
## 拖拽时至少留在屏幕内的部分
const KEEP_X := 48.0
const KEEP_Y := 24.0

@export var title: String = "状态"

var session: BattleSession
var _rows: Array = []
var _dragging: bool = false
var _drag_grab: Vector2 = Vector2.ZERO

func _ready() -> void:
	# 要能拖动就得收鼠标事件（原来设成 IGNORE，所以完全拖不动）
	mouse_filter = Control.MOUSE_FILTER_STOP
	relayout()

func set_session(s: BattleSession) -> void:
	session = s
	_rows = []
	relayout()

func row_count() -> int:
	return mini(_rows.size(), MAX_ROWS)

func title_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size.x, TITLE_H))

func relayout() -> void:
	var r := maxi(row_count(), 1)
	size = Vector2(WIDTH, TITLE_H + PAD * 2.0 + float(r) * ROW_H)
	_clamp_position()
	queue_redraw()

func _process(_delta: float) -> void:
	if session == null:
		return
	var rows := session.status_rows()
	if rows != _rows:
		_rows = rows
		relayout()
	else:
		queue_redraw()

# ---------------------------------------------------------------- 拖动

func clamp_to(viewport: Vector2) -> void:
	position.x = clampf(position.x, KEEP_X - size.x, viewport.x - KEEP_X)
	position.y = clampf(position.y, 0.0, viewport.y - KEEP_Y)

func _clamp_position() -> void:
	if not is_inside_tree():
		return
	clamp_to(ViewportFrame.GAME_SIZE)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed and title_rect().has_point(mb.position):
			_dragging = true
			_drag_grab = mb.position
			accept_event()
		elif not mb.pressed and _dragging:
			_dragging = false
			accept_event()
		return
	if event is InputEventMouseMotion and _dragging:
		position += (event as InputEventMouseMotion).position - _drag_grab
		_clamp_position()
		accept_event()

# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	_draw_raised(Rect2(Vector2.ZERO, size), FACE)
	var t := Rect2(Vector2.ZERO, Vector2(size.x, TITLE_H))
	draw_rect(Rect2(t.position + Vector2(3.0, 3.0), t.size - Vector2(6.0, 5.0)), TITLE_BG, true)
	var cap := title
	if session != null and session.player_state != null:
		cap = "%s · LV %d" % [title, int(session.player_state.get("player_lv"))]
	draw_string(ThemeDB.fallback_font, Vector2(10.0, 17.0), cap, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20.0, 13, TITLE_TEXT)

	if _rows.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(PAD + 4.0, TITLE_H + PAD + 14.0), "（未在战斗中）",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT_DIM)
		return

	for i in range(row_count()):
		var row: Dictionary = _rows[i]
		var y := TITLE_H + PAD + float(i) * ROW_H
		draw_string(ThemeDB.fallback_font, Vector2(PAD + 4.0, y + 14.0), String(row["name"]),
			HORIZONTAL_ALIGNMENT_LEFT, 96.0, 13, TEXT)
		var bar := Rect2(PAD + 104.0, y + 4.0, size.x - PAD * 2.0 - 178.0, 12.0)
		_draw_sunken(bar, FACE)
		var ratio: float = clampf(float(row["ratio"]), 0.0, 1.0)
		var w := (bar.size.x - 4.0) * ratio
		if w > 0.5:
			var col := BAR_PLAYER if bool(row["is_player"]) else BAR_ENEMY
			draw_rect(Rect2(bar.position + Vector2(2.0, 2.0), Vector2(w, bar.size.y - 4.0)), col, true)
		# 隐藏线「先算后悟」推演刻度线（当敌人 understand_rule.max_hp_ratio < 1.0 时绘制银紫竖刻度）
		if not bool(row["is_player"]) and session != null and session.enemy != null and session.enemy.definition != null:
			var ur := session.enemy.definition.understand_rule
			if ur != null and ur.max_hp_ratio < 0.999 and ur.max_hp_ratio > 0.01:
				var tick_x := bar.position.x + 2.0 + (bar.size.x - 4.0) * ur.max_hp_ratio
				draw_line(Vector2(tick_x, bar.position.y - 1.0), Vector2(tick_x, bar.end.y + 1.0), Color("#d6b8ff"), 2.0)
		var val_text := "%d%%" % int(round(ratio * 100.0))
		if bool(row["is_player"]) and session != null:
			val_text = "%d/%d" % [int(ceil(session.player_hp)), int(round(session.player_max_hp))]
		draw_string(ThemeDB.fallback_font, Vector2(bar.end.x + 8.0, y + 14.0), val_text,
			HORIZONTAL_ALIGNMENT_RIGHT, 62.0, 12, TEXT)

# ---------------------------------------------------------------- Win95 边框

func _draw_raised(r: Rect2, fill: Color) -> void:
	draw_rect(r, fill, true)
	var p := r.position
	var e := r.end
	draw_line(p, Vector2(e.x, p.y), LIGHT, 1.0)
	draw_line(p, Vector2(p.x, e.y), LIGHT, 1.0)
	draw_line(Vector2(p.x, e.y - 1.0), e - Vector2.ONE, DARK, 1.0)
	draw_line(Vector2(e.x - 1.0, p.y), e - Vector2.ONE, DARK, 1.0)
	var q := p + Vector2.ONE
	var f := e - Vector2.ONE
	draw_line(q, Vector2(f.x, q.y), HILIGHT, 1.0)
	draw_line(q, Vector2(q.x, f.y), HILIGHT, 1.0)
	draw_line(Vector2(q.x, f.y - 1.0), f - Vector2.ONE, SHADOW, 1.0)
	draw_line(Vector2(f.x - 1.0, q.y), f - Vector2.ONE, SHADOW, 1.0)

func _draw_sunken(r: Rect2, fill: Color) -> void:
	draw_rect(r, fill, true)
	var p := r.position
	var e := r.end
	draw_line(p, Vector2(e.x, p.y), SHADOW, 1.0)
	draw_line(p, Vector2(p.x, e.y), SHADOW, 1.0)
	draw_line(Vector2(p.x, e.y - 1.0), e - Vector2.ONE, LIGHT, 1.0)
	draw_line(Vector2(e.x - 1.0, p.y), e - Vector2.ONE, LIGHT, 1.0)
	var q := p + Vector2.ONE
	var f := e - Vector2.ONE
	draw_line(q, Vector2(f.x, q.y), DARK, 1.0)
	draw_line(q, Vector2(q.x, f.y), DARK, 1.0)
	draw_line(Vector2(q.x, f.y - 1.0), f - Vector2.ONE, HILIGHT, 1.0)
	draw_line(Vector2(f.x - 1.0, q.y), f - Vector2.ONE, HILIGHT, 1.0)
