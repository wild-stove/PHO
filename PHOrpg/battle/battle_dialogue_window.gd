class_name BattleDialogueWindow
extends Control
## 战斗底部字幕窗口（Win95 经典桌面风格，与 HealthPanel / WindowsMenu 完全统一）：
##   - 默认紧贴战场正下方（190, 612, 900×96），不与顶部血条或中央战场重叠
##   - 同样支持按住标题栏拖拽，保持全套战斗 UI 交互一致

const FACE := Color("c0c0c0")
const LIGHT := Color("ffffff")
const HILIGHT := Color("dfdfdf")
const SHADOW := Color("808080")
const DARK := Color("000000")
const TITLE_BG := Color("000080")
const TITLE_TEXT := Color("ffffff")
const TEXT := Color("000000")
const TEXT_BG := Color("f6f7fa")

const TITLE_H := 24.0
const PAD := 6.0
const DEFAULT_SIZE := Vector2(900.0, 96.0)
const KEEP_X := 60.0
const KEEP_Y := 24.0

@export var title: String = "观测记录"

var speaker: String = ""
var text: String = ""

var _dragging: bool = false
var _drag_grab: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = DEFAULT_SIZE
	queue_redraw()

func set_line(line: String, target_name: String = "") -> void:
	if text == line and speaker == target_name:
		return
	text = line
	speaker = target_name
	queue_redraw()

func title_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size.x, TITLE_H))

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

func _draw() -> void:
	var fnt := ThemeDB.fallback_font
	_draw_raised(Rect2(Vector2.ZERO, size), FACE)
	var t := title_rect()
	draw_rect(Rect2(t.position + Vector2(3.0, 3.0), t.size - Vector2(6.0, 5.0)), TITLE_BG, true)
	var cap := title if speaker == "" else "%s · %s" % [title, speaker]
	draw_string(fnt, Vector2(10.0, 17.0), cap, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20.0, 13, TITLE_TEXT)

	var body := Rect2(PAD, TITLE_H + PAD, size.x - PAD * 2.0, size.y - TITLE_H - PAD * 2.0)
	_draw_sunken(body, TEXT_BG)
	var display := text if text != "" else "……"
	draw_string(fnt, body.position + Vector2(14.0, body.size.y * 0.5 + 7.0), display,
		HORIZONTAL_ALIGNMENT_LEFT, body.size.x - 28.0, 18, TEXT)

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
