class_name WorldCmdBar
extends CanvasLayer
## 大世界底部 cmd.exe 调查/对话终端条（复用 BattleDialogueWindow）：
## 供大世界 InspectPoint（路牌、环境物件、非战斗路人、隐藏拾取物如 fx-991CN CW）使用。
## 打开时冻结玩家移动，按 E / Enter / Esc 翻页或关闭。

signal closed()

const ADVANCE_ACTIONS := ["interact", "confirm", "cancel"]

var _dlg: BattleDialogueWindow = null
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
	_dlg.size = Vector2(900.0, 96.0)
	_dlg.position = Vector2(190.0, 612.0)
	_dlg.visible = false
	add_child(_dlg)
	visible = false

func is_active() -> bool:
	return _active

func show_lines(speaker: String, lines: Array) -> void:
	if lines.is_empty():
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
	visible = false
	_dlg.visible = false
	_lines.clear()
	_set_player_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)
	closed.emit()

func _process(_delta: float) -> void:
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
