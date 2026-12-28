class_name ShopUI
extends Node
## 商店界面协调者（与 SaveUI 同构）：门店按 E 唤起 -> 冻结世界 -> 打开 Win95 购买窗。

@export var window: ShopWindow
@export var world_layers: Array[Node] = []

func _ready() -> void:
	add_to_group("shop_ui")
	if window == null:
		window = get_node_or_null("../ShopWindow") as ShopWindow
	if world_layers.is_empty():
		var ui_layer := get_parent()
		var main := ui_layer.get_parent() if ui_layer != null else null
		if main != null:
			for n in ["MapLayer", "EntityLayer"]:
				var node := main.get_node_or_null(n)
				if node != null:
					world_layers.append(node)
	if window != null and not window.closed.is_connected(_close):
		window.closed.connect(_close)

func is_open() -> bool:
	return window != null and window.visible

func begin_shop(shop_name: String = "圆辅导", tagline: String = "同学，这水平得报个冲刺班。") -> void:
	if window == null or window.visible:
		return
	_set_world_frozen(true)
	if not GameState.has_mode(GameState.Mode.MENU):
		GameState.push_mode(GameState.Mode.MENU)
	window.open_shop(shop_name, tagline)

func _close() -> void:
	if window != null:
		window.visible = false
	_set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.MENU):
		GameState.pop_mode_of(GameState.Mode.MENU)

func _set_world_frozen(frozen: bool) -> void:
	for n in world_layers:
		if n == null:
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
