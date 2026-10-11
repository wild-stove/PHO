class_name Win95ListWindow
extends Control
## Win95「列表窗口」底座：主界面与存档选择共用。
##
## 子类只需要实现 rows()（每行 {label, enabled}）与 on_row(index)。
## 方向键上下 + 回车 + 鼠标点击 + 拖拽标题栏，全部在这里实现一次。

signal row_chosen(index: int)

const TITLE_H := 26.0
const PAD := 8.0
const ROW_H := 30.0
const ROW_GAP := 5.0
## 子类可以覆盖（存档选择的槽位信息很长）
var width: float = 380.0
const HEADER_H := 30.0

@export var title: String = "窗口"

var cursor: int = 0
var _pressed_item: int = -1
var _hover_item: int = -1
var _dragging: bool = false
var _drag_grab: Vector2 = Vector2.ZERO
var gate := InputGate.new()

const NAV_ACTIONS := ["move_up", "move_down", "confirm", "cancel"]

## 本窗口会**轮询**的所有动作。**必须全覆盖** —— 闸门只对它认识的动作播种，
## 漏掉的那个会被「打开它的那一次按键」立刻当成新按下（踩过：Q 打开面板又立刻关掉）。
func gate_actions() -> Array:
	return NAV_ACTIONS

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# 窗口必须先 open() 才出现 —— 否则会带着空行数据先亮一次
	visible = false
	relayout()

# ---------------------------------------------------------------- 子类实现

## 每行：{"label": String, "enabled": bool}
func rows() -> Array:
	return []

func on_row(_index: int) -> void:
	pass

## 取消键（Esc / K）。默认什么都不做 —— 主界面必须选一个，所以不接。
## 子类要支持「返回上一层」就在这里发信号（存档窗口就是）。
func on_cancel() -> void:
	pass

func header_lines() -> Array:
	return []

# ---------------------------------------------------------------- 布局

func row_count() -> int:
	return rows().size()

func row_enabled(i: int) -> bool:
	var r := rows()
	if i < 0 or i >= r.size():
		return false
	return bool((r[i] as Dictionary).get("enabled", true))

func row_label(i: int) -> String:
	var r := rows()
	if i < 0 or i >= r.size():
		return ""
	return String((r[i] as Dictionary).get("label", ""))

func title_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size.x, TITLE_H))

func row_rect(i: int) -> Rect2:
	var y := TITLE_H + PAD + float(header_lines().size()) * HEADER_H + float(i) * (ROW_H + ROW_GAP)
	return Rect2(PAD, y, size.x - PAD * 2.0, ROW_H)

func row_at(local: Vector2) -> int:
	for i in range(row_count()):
		if row_rect(i).has_point(local):
			return i
	return -1

func relayout() -> void:
	var head := float(header_lines().size()) * HEADER_H
	var n := float(maxi(row_count(), 1))
	var h := TITLE_H + PAD * 2.0 + head + n * ROW_H + maxf(n - 1.0, 0.0) * ROW_GAP
	size = Vector2(width, h)
	queue_redraw()

func open() -> void:
	visible = true
	cursor = first_enabled()
	gate.reset(gate_actions())
	relayout()
	place()
	_clamp()

func place() -> void:
	if not is_inside_tree():
		return
	Win95.center_in(self, get_viewport_rect().size)

func _clamp() -> void:
	if not is_inside_tree():
		return
	Win95.clamp_position(self, get_viewport_rect().size)

## 关掉窗口。子类可以覆写并调 super() 再加自己的收尾。
func close() -> void:
	visible = false
	_dragging = false
	_pressed_item = -1
	_hover_item = -1
	gate.clear()

func first_enabled() -> int:
	for i in range(row_count()):
		if row_enabled(i):
			return i
	return 0

func move_cursor(step: int) -> void:
	var n := row_count()
	if n <= 0 or step == 0:
		return
	var i := cursor
	for _k in range(n):
		i = wrapi(i + step, 0, n)
		if row_enabled(i):
			cursor = i
			queue_redraw()
			return

func confirm_current() -> void:
	if not row_enabled(cursor):
		return
	row_chosen.emit(cursor)
	on_row(cursor)

# ---------------------------------------------------------------- 输入

func _pressed_edge(action: String) -> bool:
	return gate.pressed_edge(action)

func _process(_delta: float) -> void:
	if not visible:
		return
	if _pressed_edge("cancel"):
		on_cancel()
		return
	if _pressed_edge("move_down"):
		move_cursor(1)
	if _pressed_edge("move_up"):
		move_cursor(-1)
	if _pressed_edge("confirm"):
		confirm_current()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if title_rect().has_point(mb.position):
				_dragging = true
				_drag_grab = mb.position
			else:
				var i := row_at(mb.position)
				if i >= 0:
					cursor = i
					_pressed_item = i
			accept_event()
			return
		if _dragging:
			_dragging = false
			accept_event()
			return
		if _pressed_item >= 0:
			var idx := _pressed_item
			_pressed_item = -1
			if row_at(mb.position) == idx:
				cursor = idx
				confirm_current()
			queue_redraw()
			accept_event()
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			position += mm.position - _drag_grab
			_clamp()
			accept_event()
			return
		var h := row_at(mm.position)
		if h != _hover_item:
			_hover_item = h
			queue_redraw()

# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	Win95.raised(self, Rect2(Vector2.ZERO, size))
	Win95.title_bar(self, title_rect(), title)

	var head := header_lines()
	for i in range(head.size()):
		draw_string(ThemeDB.fallback_font, Vector2(PAD + 4.0, TITLE_H + PAD + float(i) * HEADER_H + 14.0),
			String(head[i]), HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0 - 8.0, 12, Win95.TEXT_DISABLED)

	for i in range(row_count()):
		var r := row_rect(i)
		if _pressed_item == i:
			Win95.sunken(self, r)
		else:
			Win95.raised(self, r)
		var enabled := row_enabled(i)
		var col := Win95.TEXT if enabled else Win95.TEXT_DISABLED
		var dx := 14.0 if (_pressed_item == i or _hover_item == i) else 13.0
		draw_string(ThemeDB.fallback_font, r.position + Vector2(dx, 20.0), row_label(i),
			HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 22.0, 14, col)
		if i == cursor and enabled:
			Win95.focus_dotted(self, Rect2(r.position + Vector2(3.0, 3.0), r.size - Vector2(6.0, 6.0)))
