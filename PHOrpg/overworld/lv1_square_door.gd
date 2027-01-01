class_name Lv1SquareDoor
extends InspectPoint
## 第 1 关主线关底「方形门」推门机关：按 [E] 推开厚重金属方形门，步入大片留白的矢量场内殿。

var is_open: bool = false

func _ready() -> void:
	super()
	if Progress.is_resolved("accel_boss") or Progress.is_battle_done("lv1_accel_boss"):
		open_door()

func _process(delta: float) -> void:
	super(delta)
	if not is_open and (Progress.is_resolved("accel_boss") or Progress.is_battle_done("lv1_accel_boss")):
		open_door()

func open_door() -> void:
	if is_open:
		return
	is_open = true
	if is_inside_tree():
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "confirm", -3.0)
	var parent_n := get_parent()
	if parent_n != null:
		var gate := parent_n.get_node_or_null("SquareDoorGate")
		if gate != null and gate.has_method("set_open"):
			gate.call("set_open", true)
		var scen := parent_n.get_node_or_null("Scenery")
		if scen != null and scen.has_method("set_door_open"):
			scen.call("set_door_open", true)
	lines = PackedStringArray(["厚重的金属方形门缓缓向两侧滑开，前方是大片留白的矢量场内殿。"])
	prompt = "[E] 观测门框"

func _activate() -> void:
	if Progress.is_resolved("accel_boss") or Progress.is_battle_done("lv1_accel_boss"):
		open_door()
	super._activate()
