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
	lines = PackedStringArray(["（占位文案）方形门已向两侧滑开，按 [E] 步入下一章。"])
	prompt = "[E] 步入方形门"

func _activate() -> void:
	if Progress.is_resolved("accel_boss") or Progress.is_battle_done("lv1_accel_boss"):
		if not is_open:
			open_door()
		var bl := get_tree().get_first_node_in_group("battle_layer") as BattleLayer
		if bl == null:
			bl = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
		if bl != null:
			bl.start_story("lv1_chapter_clear_main")
			return
	super._activate()
