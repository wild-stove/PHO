@tool
class_name MapRegistry
extends Resource
## map_id -> 场景路径 + 默认落点。地图之间只引用 id。

@export var entries: Dictionary = {}

func register(map_id: String, scene: String, spawn: String = "start") -> void:
	entries[map_id] = {"scene": scene, "spawn": spawn}

func has_map(map_id: String) -> bool:
	return entries.has(map_id)

func scene_path(map_id: String) -> String:
	var e: Variant = entries.get(map_id, null)
	if e is String:
		return String(e)
	if e is Dictionary:
		return String(e.get("scene", ""))
	return ""

func default_spawn(map_id: String) -> String:
	var e: Variant = entries.get(map_id, null)
	if e is Dictionary:
		return String(e.get("spawn", "start"))
	return "start"

func ids() -> Array:
	return entries.keys()
