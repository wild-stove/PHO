class_name BattleDialogueWindow
extends Control
## 战斗底部字幕窗口（Win95 命令提示符 cmd.exe 风格）：
##   - 经典 Win95 外框与蓝标题栏 + 纯黑终端视口 (#000000) + 银灰文字 (#cccccc) + 闪烁下划线光标 _
##   - 支持多目标同屏分列显示各自命令行提示符（C:\LV0\目标> ...），已可理解高亮为经典终端亮绿
##   - 文本更新时从 > 提示符后逐字打字机打印，并保留单目标时的上一行淡灰历史记录

const FACE := Color("c0c0c0")
const LIGHT := Color("ffffff")
const HILIGHT := Color("dfdfdf")
const SHADOW := Color("808080")
const DARK := Color("000000")
const TITLE_BG := Color("000080")
const TITLE_TEXT := Color("ffffff")

const CMD_BG := Color("000000")
const CMD_TEXT := Color("cccccc")
const CMD_BRIGHT := Color("ffffff")
const CMD_DIM := Color("6e6e6e")
const CMD_READY := Color("4cf07a")

const TITLE_H := 24.0
const PAD := 6.0
const DEFAULT_SIZE := Vector2(900.0, 96.0)
const KEEP_X := 60.0
const KEEP_Y := 24.0
const CHARS_PER_SEC := 40.0
const FLASH_DURATION := 0.26

@export var title: String = "C:\\PHOrpg\\cmd.exe"
@export var prompt_root: String = "C:\\LV0"
@export var continue_hint: String = ""

var speaker: String = ""
var text: String = ""

## 每项: {key: String, name: String, text: String, ready: bool, active: bool, reveal: float, flash: float}
var _entries: Array = []
var _history_line: String = "PHOrpg [版本 LV.0 高树]  (c) 观测终端。保留所有权利。"
var _anim_t: float = 0.0
var _dragging: bool = false
var _drag_grab: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = DEFAULT_SIZE
	queue_redraw()

func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	var dirty := false
	for e in _entries:
		var full_len := float(String(e["text"]).length())
		if float(e["reveal"]) < full_len:
			e["reveal"] = minf(float(e["reveal"]) + delta * CHARS_PER_SEC, full_len)
			dirty = true
		if float(e["flash"]) > 0.0:
			e["flash"] = maxf(float(e["flash"]) - delta, 0.0)
			dirty = true
	if dirty or fmod(_anim_t, 0.45) < delta:
		queue_redraw()

func set_line(line: String, target_name: String = "") -> void:
	set_lines([{"index": 0, "name": target_name, "text": line, "ready": false, "active": true}])

func set_lines(lines: Array) -> void:
	var prev_by_key: Dictionary = {}
	for old_e in _entries:
		prev_by_key[String(old_e["key"])] = old_e

	# 单目标切换新台词时，把上一句压入上方淡灰历史行（模拟真实 cmd 滚动）
	if _entries.size() == 1 and lines.size() == 1:
		var old_txt := String(_entries[0]["text"])
		var new_txt := String((lines[0] as Dictionary).get("text", ""))
		if old_txt != "" and old_txt != new_txt:
			_history_line = "%s\\%s>%s" % [prompt_root, String(_entries[0]["name"]), old_txt]

	var next_entries: Array = []
	for i in range(lines.size()):
		var item: Dictionary = lines[i]
		var key := "%s:%s" % [str(item.get("index", i)), String(item.get("name", ""))]
		var txt := String(item.get("text", ""))
		var nm := String(item.get("name", ""))
		var ready := bool(item.get("ready", false))
		var active := bool(item.get("active", false))
		var reveal := 0.0
		var flash := FLASH_DURATION
		if prev_by_key.has(key):
			var prev: Dictionary = prev_by_key[key]
			if String(prev["text"]) == txt and bool(prev["ready"]) == ready:
				reveal = float(prev["reveal"])
				flash = float(prev["flash"])
		next_entries.append({
			"key": key,
			"name": nm,
			"text": txt,
			"ready": ready,
			"active": active,
			"reveal": reveal,
			"flash": flash,
		})

	_entries = next_entries
	if not _entries.is_empty():
		speaker = String(_entries[0]["name"])
		text = String(_entries[0]["text"])
	else:
		speaker = ""
		text = ""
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
	# 经典 CMD 左上角迷你黑底 C:\ 图标
	var ico := Rect2(7.0, 5.0, 16.0, 14.0)
	draw_rect(ico, CMD_BG, true)
	draw_rect(ico, Color("c0c0c0"), false, 1.0)
	draw_string(fnt, Vector2(8.5, 15.0), "C:", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, LIGHT)
	var cap := title
	if _entries.size() == 1 and speaker != "":
		cap = "%s - %s" % [title, speaker]
	elif _entries.size() > 1:
		cap = "%s - %d 个目标" % [title, _entries.size()]
	draw_string(fnt, Vector2(28.0, 17.0), cap, HORIZONTAL_ALIGNMENT_LEFT, size.x - 38.0, 13, TITLE_TEXT)

	var body := Rect2(PAD, TITLE_H + PAD, size.x - PAD * 2.0, size.y - TITLE_H - PAD * 2.0)
	_draw_sunken(body, CMD_BG)
	if _entries.is_empty():
		draw_string(fnt, body.position + Vector2(12.0, body.size.y * 0.5 + 6.0), "%s>_" % prompt_root,
			HORIZONTAL_ALIGNMENT_LEFT, body.size.x - 24.0, 15, CMD_TEXT)
		return

	var cursor_on := fmod(_anim_t, 0.9) < 0.48
	if _entries.size() == 1:
		_draw_single_cmd(fnt, body, _entries[0], cursor_on)
	else:
		_draw_multi_cmd(fnt, body, cursor_on)

func _draw_single_cmd(fnt: Font, body: Rect2, e: Dictionary, cursor_on: bool) -> void:
	# 第 1 行：淡灰历史行（模拟真实 cmd 终端滚动）
	draw_string(fnt, body.position + Vector2(12.0, 21.0), _history_line,
		HORIZONTAL_ALIGNMENT_LEFT, body.size.x - 24.0, 13, CMD_DIM)
	# 第 2 行：当前活跃命令行
	var nm := String(e["name"])
	var prefix := "%s\\%s> " % [prompt_root, nm] if nm != "" else "%s> " % prompt_root
	var full := String(e["text"])
	var shown_n := clampi(int(floor(float(e["reveal"]))), 0, full.length())
	var shown := full.substr(0, shown_n)
	var flash_t := clampf(float(e["flash"]) / FLASH_DURATION, 0.0, 1.0)
	var base_col := CMD_READY if bool(e["ready"]) else CMD_TEXT
	var col := base_col.lerp(CMD_BRIGHT, flash_t * 0.75)
	var line_text := prefix + shown
	var y := body.position.y + 47.0
	draw_string(fnt, Vector2(body.position.x + 12.0, y), line_text,
		HORIZONTAL_ALIGNMENT_LEFT, body.size.x - 36.0, 16, col)
	if cursor_on or shown_n < full.length():
		var tw := fnt.get_string_size(line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(fnt, Vector2(body.position.x + 12.0 + tw, y), "_", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, CMD_BRIGHT)
	if continue_hint != "":
		var hw := fnt.get_string_size(continue_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(fnt, Vector2(body.end.x - hw - 10.0, body.end.y - 6.0), continue_hint,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.58, 0.78, 0.84, 0.88))

func _draw_multi_cmd(fnt: Font, body: Rect2, cursor_on: bool) -> void:
	var count := mini(_entries.size(), 3)
	var pad_y := 4.0
	var row_h := (body.size.y - pad_y * 2.0) / float(count)
	var fsize := 15 if count == 2 else 13
	for i in range(count):
		var e: Dictionary = _entries[i]
		var nm := String(e["name"])
		var prefix := "%s\\%s> " % [prompt_root, nm] if nm != "" else "%s> " % prompt_root
		var full := String(e["text"])
		var shown_n := clampi(int(floor(float(e["reveal"]))), 0, full.length())
		var shown := full.substr(0, shown_n)
		var flash_t := clampf(float(e["flash"]) / FLASH_DURATION, 0.0, 1.0)
		var base_col := CMD_READY if bool(e["ready"]) else CMD_TEXT
		var col := base_col.lerp(CMD_BRIGHT, flash_t * 0.8)
		var line_text := prefix + shown
		var y := body.position.y + pad_y + float(i) * row_h + row_h * 0.5 + float(fsize) * 0.34
		draw_string(fnt, Vector2(body.position.x + 12.0, y), line_text,
			HORIZONTAL_ALIGNMENT_LEFT, body.size.x - 34.0, fsize, col)
		if (bool(e["active"]) and cursor_on) or shown_n < full.length():
			var tw := fnt.get_string_size(line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
			draw_string(fnt, Vector2(body.position.x + 12.0 + tw, y), "_", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, CMD_BRIGHT)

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
