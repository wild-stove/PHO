class_name NamingScreen
extends CanvasLayer
## 角色起名界面（新游戏 -> 片头之前，致敬 Undertale）：
## 支持直接键盘输入（中英数与符号，最多 8 字符）+ 底部快捷数学符号按钮，
## 含 27 条彩蛋名字反应与 Gaster 彩蛋，确认后名字收缩成发光白炽/品红奇点进入片头。

signal name_confirmed(chosen_name: String)
signal cancelled()

const LAYER_INDEX := 92
const MAX_LEN := 8
const QUICK_SYMBOLS := ["∫", "∂", "Σ", "∞", "π", "e", "i", "+C"]

enum Step { INPUT, CONFIRM, SHRINK }

var _step: int = Step.INPUT
var _active: bool = false
var _chosen: String = ""
var _reaction: String = ""
var _blocked: bool = false
var _confirm_idx: int = 0 # 0 = 是, 1 = 不是
var _shrink_t: float = 0.0
var _time: float = 0.0
var _opened_frame: int = -1

var _root_ctrl: Control
var _input_box: LineEdit
var _sym_row: HBoxContainer
var _title_lbl: Label
var _hint_lbl: Label
var _confirm_panel: VBoxContainer
var _confirm_name_lbl: Label
var _confirm_react_lbl: Label
var _btn_yes: Button
var _btn_no: Button
var _canvas: Node2D

func _ready() -> void:
	layer = LAYER_INDEX
	if _root_ctrl == null:
		_build_ui()
	if not _active:
		visible = false
		set_process(false)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_canvas = Node2D.new()
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)

	_root_ctrl = Control.new()
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root_ctrl)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(540.0, 320.0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "给这个奇点起个名字。"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 26)
	_title_lbl.add_theme_color_override("font_color", Color("#f2f6ff"))
	vbox.add_child(_title_lbl)

	_input_box = LineEdit.new()
	_input_box.max_length = MAX_LEN
	_input_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_input_box.placeholder_text = "输入名字…"
	_input_box.custom_minimum_size = Vector2(320.0, 48.0)
	_input_box.add_theme_font_size_override("font_size", 24)
	_input_box.add_theme_color_override("font_color", Color("#5ef2e6"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, 0.95)
	sb.border_color = Color("#5ef2e6")
	sb.set_border_width_all(2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	_input_box.add_theme_stylebox_override("normal", sb)
	_input_box.add_theme_stylebox_override("focus", sb)
	_input_box.text_submitted.connect(_on_text_submitted)
	vbox.add_child(_input_box)

	_sym_row = HBoxContainer.new()
	_sym_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_sym_row.add_theme_constant_override("separation", 8)
	for sym in QUICK_SYMBOLS:
		var b := Button.new()
		b.text = sym
		b.custom_minimum_size = Vector2(42.0, 32.0)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_append_symbol.bind(sym))
		_sym_row.add_child(b)
	vbox.add_child(_sym_row)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 24)
	var b_back := Button.new()
	b_back.text = "返回"
	b_back.custom_minimum_size = Vector2(110.0, 36.0)
	b_back.pressed.connect(_cancel)
	var b_ok := Button.new()
	b_ok.text = "确定"
	b_ok.custom_minimum_size = Vector2(110.0, 36.0)
	b_ok.pressed.connect(func() -> void: _on_text_submitted(_input_box.text))
	act_row.add_child(b_back)
	act_row.add_child(b_ok)
	vbox.add_child(act_row)

	_hint_lbl = Label.new()
	_hint_lbl.text = "最多 8 个字符 · 回车确定 · Esc 返回"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 13)
	_hint_lbl.add_theme_color_override("font_color", Color("#7f90b4"))
	vbox.add_child(_hint_lbl)

	# 确认子面板
	_confirm_panel = VBoxContainer.new()
	_confirm_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm_panel.add_theme_constant_override("separation", 16)
	_confirm_panel.visible = false
	center.add_child(_confirm_panel)

	_confirm_name_lbl = Label.new()
	_confirm_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_name_lbl.add_theme_font_size_override("font_size", 34)
	_confirm_name_lbl.add_theme_color_override("font_color", Color("#ffcb57"))
	_confirm_panel.add_child(_confirm_name_lbl)

	_confirm_react_lbl = Label.new()
	_confirm_react_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_react_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_react_lbl.custom_minimum_size = Vector2(560.0, 48.0)
	_confirm_react_lbl.add_theme_font_size_override("font_size", 19)
	_confirm_react_lbl.add_theme_color_override("font_color", Color("#dce6ff"))
	_confirm_panel.add_child(_confirm_react_lbl)

	var c_row := HBoxContainer.new()
	c_row.alignment = BoxContainer.ALIGNMENT_CENTER
	c_row.add_theme_constant_override("separation", 36)
	_btn_yes = Button.new()
	_btn_yes.text = "[ 是 ]"
	_btn_yes.custom_minimum_size = Vector2(120.0, 40.0)
	_btn_yes.add_theme_font_size_override("font_size", 18)
	_btn_yes.pressed.connect(_on_confirm_yes)
	_btn_no = Button.new()
	_btn_no.text = "[ 不是 ]"
	_btn_no.custom_minimum_size = Vector2(120.0, 40.0)
	_btn_no.add_theme_font_size_override("font_size", 18)
	_btn_no.pressed.connect(_back_to_input)
	c_row.add_child(_btn_yes)
	c_row.add_child(_btn_no)
	_confirm_panel.add_child(c_row)

func open() -> void:
	if _root_ctrl == null:
		_build_ui()
	_active = true
	_step = Step.INPUT
	_chosen = ""
	_reaction = ""
	_blocked = false
	_shrink_t = 0.0
	visible = true
	_root_ctrl.visible = true
	_confirm_panel.visible = false
	_input_box.get_parent().visible = true
	_input_box.text = ""
	_opened_frame = Engine.get_process_frames()
	_input_box.grab_focus()
	set_process(true)
	_canvas.queue_redraw()

func close() -> void:
	_active = false
	visible = false
	set_process(false)

func _append_symbol(sym: String) -> void:
	if _step != Step.INPUT:
		return
	if (_input_box.text + sym).length() <= MAX_LEN:
		_input_box.text += sym
		_input_box.caret_column = _input_box.text.length()
	_input_box.grab_focus()

static func evaluate_name(raw: String) -> Dictionary:
	var s := raw.strip_edges()
	var low := s.to_lower()
	if s == "":
		return {"blocked": true, "gaster": false, "reaction": "名字不能是空集。"}
	if low == "gaster":
		return {"blocked": true, "gaster": true, "reaction": ""}
	if s == "Σ" or low == "sigma":
		return {"blocked": true, "gaster": false, "reaction": "……这个名字，已经有人在用了。"}
	if s == "∞":
		return {"blocked": true, "gaster": false, "reaction": "太长了，写不完。"}
	if low == "pho":
		return {"blocked": true, "gaster": false, "reaction": "那是这个世界的名字。"}
	if low == "sans":
		return {"blocked": true, "gaster": false, "reaction": "nope."}

	var reactions := {
		"∫": "它们在树上等你。名字撞了，大概不会介意。",
		"∂": "它们在树上等你。名字撞了，大概不会介意。",
		"0": "零。一个很好的起点。",
		"零": "零。一个很好的起点。",
		"i": "你确定你是实数吗？",
		"x": "未知数。很适合你。",
		"dx": "太小了，几乎看不见。",
		"c": "一个常数。树根下面，有很多你的同类。",
		"+c": "一个常数。树根下面，有很多你的同类。",
		"e": "自然。",
		"π": "3.14159……好，就叫这个吧。",
		"pi": "3.14159……好，就叫这个吧。",
		"newton": "苹果还没熟。",
		"牛顿": "苹果还没熟。",
		"leibniz": "∫ 会认出你的。",
		"莱布尼茨": "∫ 会认出你的。",
		"euler": "一行里放下五个数的人。",
		"欧拉": "一行里放下五个数的人。",
		"gauss": "先把 1 加到 100 再说。",
		"高斯": "先把 1 加到 100 再说。",
		"cauchy": "ε 和 δ 会很高兴见到你。",
		"柯西": "ε 和 δ 会很高兴见到你。",
		"frisk": "……你走错树了。",
		"chara": "这个名字，在另一个世界里很沉重。",
		"ipho": "考场在更远的地方。先爬完这棵树。",
		"cpho": "考场在更远的地方。先爬完这棵树。",
		"物竞": "考场在更远的地方。先爬完这棵树。",
		"竞赛牲": "……很诚实。",
		"五三": "厚度刚好。",
		"53": "厚度刚好。",
		"程稼夫": "前辈的书还摊在桌上。",
		"郑永令": "前辈的书还摊在桌上。",
		"难集": "……保重。",
		"猿辅导": "这里只有圆辅导。",
		"高数": "就在你面前。",
		"高树": "就在你面前。",
		"我": "……好。",
	}
	if reactions.has(low):
		return {"blocked": false, "gaster": false, "reaction": String(reactions[low])}
	if reactions.has(s):
		return {"blocked": false, "gaster": false, "reaction": String(reactions[s])}
	return {"blocked": false, "gaster": false, "reaction": "确定吗？"}

func _on_text_submitted(raw: String) -> void:
	if _step != Step.INPUT:
		return
	if Engine.get_process_frames() <= _opened_frame + 1:
		return
	var res := evaluate_name(raw)
	if bool(res["gaster"]):
		_cancel()
		return
	_chosen = raw.strip_edges()
	_blocked = bool(res["blocked"])
	_reaction = String(res["reaction"])
	_step = Step.CONFIRM
	_input_box.get_parent().visible = false
	_confirm_panel.visible = true
	_confirm_name_lbl.text = ("%s。" % _chosen) if _chosen != "" else "∅"
	_confirm_react_lbl.text = _reaction
	_btn_yes.disabled = _blocked
	_confirm_idx = 1 if _blocked else 0
	if _blocked:
		_btn_no.grab_focus()
	else:
		_btn_yes.grab_focus()

func _back_to_input() -> void:
	_step = Step.INPUT
	_confirm_panel.visible = false
	_input_box.get_parent().visible = true
	_input_box.grab_focus()

func _on_confirm_yes() -> void:
	if _blocked or _step != Step.CONFIRM:
		return
	_step = Step.SHRINK
	_shrink_t = 0.0
	_root_ctrl.visible = false
	_canvas.queue_redraw()

func _cancel() -> void:
	close()
	cancelled.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		if _step == Step.CONFIRM:
			_back_to_input()
		elif _step == Step.INPUT:
			_cancel()

func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	if _step == Step.SHRINK:
		_shrink_t += delta
		_canvas.queue_redraw()
		if _shrink_t >= 0.72:
			var final_name := _chosen
			close()
			name_confirmed.emit(final_name)
	else:
		_canvas.queue_redraw()

func _on_canvas_draw() -> void:
	var c := Vector2(640.0, 360.0)
	if _step == Step.SHRINK:
		var t := clampf(_shrink_t / 0.72, 0.0, 1.0)
		var f := NpcVisual._font()
		if t < 0.65:
			var sc := lerpf(1.0, 0.12, t / 0.65)
			var fsz := maxi(int(round(36.0 * sc)), 8)
			var tw := f.get_string_size(_chosen, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
			_canvas.draw_string(f, Vector2(c.x - tw * 0.5, c.y + float(fsz) * 0.35),
				_chosen, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(1.0, 0.92, 0.96, 1.0 - t * 0.9))
		var r := lerpf(2.0, 11.0, sin(t * PI))
		_canvas.draw_circle(c, r * 2.4, Color(1.0, 0.2, 0.48, 0.28 * (1.0 - t * 0.4)))
		_canvas.draw_circle(c, r, Color("#fff2f8"))
		_canvas.draw_circle(c, r * 0.42, Color("#ff337a"))
		return
	# 背景微弱漂浮奇点与暗淡星点
	var pulse := 0.5 + 0.5 * sin(_time * 2.6)
	_canvas.draw_circle(Vector2(640.0, 148.0), 14.0 + pulse * 3.0, Color(1.0, 0.2, 0.48, 0.14))
	_canvas.draw_circle(Vector2(640.0, 148.0), 5.0, Color("#fff2f8"))
	_canvas.draw_circle(Vector2(640.0, 148.0), 2.2, Color("#ff337a"))
