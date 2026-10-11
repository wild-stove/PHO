class_name Portal
extends TriggerArea
## 传送门 = 触发区（§2.7）+ 切图动作。**单向，永远生效，不设防抖。**
##
## 双向 = 两个错开的门：去程"出1 → 入2"，回程"出2 → 入1"。
## 目标点运行时可改（set_target / 覆写 resolve_destination），所以
##「第2关同一扇门按穿过次数指向不同区域」不需要摆三扇门。

enum TravelMode { CUT, SEAMLESS }

@export var target_map: String = ""
@export var target_spawn: String = ""
@export var travel_mode: TravelMode = TravelMode.CUT
## < 0 表示用目标地图自己的 transition_duration
@export var duration_override: float = -1.0

var map_manager: Node = null

func _ready() -> void:
	super()
	if map_manager == null:
		map_manager = get_tree().get_first_node_in_group("map_manager")
	if not triggered.is_connected(_on_triggered):
		triggered.connect(_on_triggered)

## 运行时改目标点。
func set_target(map_id: String, spawn_id: String) -> void:
	target_map = map_id
	target_spawn = spawn_id

## 覆写点：要按状态动态决定目的地时覆写它（例如第2关按穿过次数）。
func resolve_destination() -> Dictionary:
	return {"map": target_map, "spawn": target_spawn}

func is_usable() -> bool:
	return enabled and target_map != ""

func _on_triggered(agent: Node) -> void:
	if not is_usable() or map_manager == null:
		return
	var d := resolve_destination()
	var m := String(d.get("map", ""))
	var sp := String(d.get("spawn", ""))
	if m == "":
		return
	map_manager.goto(m, sp, agent, duration_override)
