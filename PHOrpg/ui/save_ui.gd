class_name SaveUI
extends Node
## 存档界面协调者：存档点按 E 唤起 -> 弹窗口选槽位 -> **写档**。
##
## 「写」这个动作放在这里，窗口只负责「选」—— 这样 UI 不碰持久化，
## 存档口径要改（比如以后加自动存档点）只动这一个地方。

signal saved(slot: int)

@export var window: SaveSelect
@export var world_layers: Array[Node] = []

func _ready() -> void:
	add_to_group("save_ui")
	if window == null:
		window = get_node_or_null("../SaveSlotWindow") as SaveSelect
	if world_layers.is_empty():
		var ui_layer := get_parent()
		var main := ui_layer.get_parent() if ui_layer != null else null
		if main != null:
			for n in ["MapLayer", "EntityLayer"]:
				var node := main.get_node_or_null(n)
				if node != null:
					world_layers.append(node)
	if window != null:
		window.slot_chosen.connect(_on_slot_chosen)
		window.cancelled.connect(_close)

func is_open() -> bool:
	return window != null and window.visible

func begin_save() -> void:
	if window == null or window.visible:
		return
	window.mode = SaveSelect.Mode.SAVE
	# 参考 Undertale / Deltarune / OMORI：存档点回满血，彻底杜绝 BOSS 门口残血死档；
	# 级数碎片则负责战中分回合续航与长探索补血。
	Progress.restore_hp()
	_capture_player_position()
	_set_world_frozen(true)
	if not GameState.has_mode(GameState.Mode.MENU):
		GameState.push_mode(GameState.Mode.MENU)
	window.refresh()

## 记下玩家现在的精确位置 —— 读档要回到这里，而不是回到地图的 spawn 点。
func _capture_player_position() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	Progress.last_pos = p.global_position
	Progress.has_last_pos = true

func _on_slot_chosen(slot: int) -> void:
	var ok := Progress.save_game(slot)
	if ok:
		saved.emit(slot)
	_close()
	if ok:
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "save_chime", -4.0)
		var bar := get_tree().get_first_node_in_group("world_cmd_bar")
		if bar != null and bar.has_method("show_toast"):
			bar.call("show_toast", "已存档至槽位 %d（HP 已回满）" % (slot + 1), Color("#5ef2e6"), 2.4)

func _close() -> void:
	if window != null:
		window.visible = false
	_set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)

## 存档窗口是模态：打开时地图与玩家全停（和战斗层的冻结同一套做法）
func _set_world_frozen(frozen: bool) -> void:
	for n in world_layers:
		if n == null:
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
