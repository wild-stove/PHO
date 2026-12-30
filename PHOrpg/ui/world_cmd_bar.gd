class_name WorldCmdBar
extends CanvasLayer
## 大世界底部 cmd.exe 调查/对话终端条（复用 BattleDialogueWindow）：
## 供大世界 InspectPoint（路牌、环境物件、非战斗路人、隐藏拾取物如 fx-991CN CW）使用。
## 打开时冻结玩家移动，按 E / Enter / Esc 翻页或关闭。

signal closed()

const ADVANCE_ACTIONS := ["interact", "confirm", "cancel"]

var _dlg: BattleDialogueWindow = null
var _toast_box: Control = null
var _toast_label: Label = null
var _toast_timer: float = 0.0
var _lines: Array[String] = []
var _speaker: String = ""
var _idx: int = 0
var _active: bool = false
var _gate := InputGate.new()
var _entity_layer: Node = null

func _ready() -> void:
	layer = 45
	add_to_group("world_cmd_bar")
	_dlg = BattleDialogueWindow.new()
	_dlg.name = "WorldDialogue"
	_dlg.continue_hint = "[Enter / E] 继续"
	_dlg.size = Vector2(900.0, 96.0)
	_dlg.position = Vector2(190.0, 612.0)
	_dlg.visible = false
	add_child(_dlg)

	# 顶部轻量非阻塞提示条（存档成功、获得物品等即时反馈）
	var panel := PanelContainer.new()
	panel.name = "ToastPanel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.12, 0.92)
	sb.border_color = Color("#5ef2e6")
	sb.set_border_width_all(2)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(390.0, 22.0)
	panel.custom_minimum_size = Vector2(500.0, 36.0)
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast_label.add_theme_color_override("font_color", Color("#f0f6ff"))
	panel.add_child(_toast_label)
	add_child(panel)
	_toast_box = panel
	visible = false

func show_toast(text: String, accent: Color = Color("#5ef2e6"), duration: float = 2.4) -> void:
	if _toast_box == null or _toast_label == null:
		return
	var sb := _toast_box.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = accent
	_toast_label.text = text
	_toast_timer = duration
	_toast_box.visible = true
	_toast_box.modulate.a = 1.0
	visible = true

func is_active() -> bool:
	return _active

func show_lines(speaker: String, lines: Variant) -> void:
	if lines == null or lines.is_empty():
		return
	_speaker = speaker
	_lines.clear()
	for l in lines:
		_lines.append(String(l))
	_idx = 0
	_active = true
	visible = true
	_dlg.visible = true
	_dlg.set_line(_lines[0], _speaker)
	_gate.reset(ADVANCE_ACTIONS)
	_set_player_frozen(true)
	if not GameState.has_mode(GameState.Mode.MENU):
		GameState.push_mode(GameState.Mode.MENU)

func close() -> void:
	if not _active:
		return
	_active = false
	_dlg.visible = false
	if _toast_timer <= 0.0:
		visible = false
	_lines.clear()
	_set_player_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)
	closed.emit()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_box != null:
			_toast_box.modulate.a = clampf(_toast_timer / 0.45, 0.0, 1.0)
			if _toast_timer <= 0.0:
				_toast_box.visible = false
				if not _active:
					visible = false
	if not _active:
		return
	for act in ADVANCE_ACTIONS:
		if _gate.pressed_edge(act):
			_advance()
			return

func _advance() -> void:
	_idx += 1
	if _idx >= _lines.size():
		close()
		return
	_dlg.set_line(_lines[_idx], _speaker)

func _set_player_frozen(frozen: bool) -> void:
	if _entity_layer == null and get_parent() != null:
		_entity_layer = get_parent().get_node_or_null("EntityLayer")
	if _entity_layer != null:
		_entity_layer.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
