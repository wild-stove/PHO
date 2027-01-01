class_name Lv1BridgeHint
extends InspectPoint
## 倒立回廊北方悬桥检查点：按悬桥是否已升起动态切换提示词与查看文案。

func _is_bridge_raised() -> bool:
	var parent_n := get_parent()
	if parent_n == null:
		return false
	var lm := parent_n.get_node_or_null("InvertedLandmark")
	if lm != null and lm.has_method("is_stabilized") and bool(lm.call("is_stabilized")):
		return true
	var gate := parent_n.get_node_or_null("BridgeGate")
	if gate != null and "is_open" in gate and bool(gate.get("is_open")):
		return true
	return false

func _sync_copy() -> void:
	if _is_bridge_raised():
		prompt = "[E] 观测悬桥"
		lines = PackedStringArray(["（占位文案）高频微颤中的倒立细杆已经稳住，北方悬桥已完全升起，可直接通行。"])
	else:
		prompt = "[E] 检查断桥"
		lines = PackedStringArray(["（占位文案）北方悬桥尚未升起：需先踩左右飞轮提高激振频率至临界值以上，再按 [E] 拉动中央起摆杠杆使细杆倒立稳住。"])

func _process(delta: float) -> void:
	_sync_copy()
	super(delta)

func _activate() -> void:
	_sync_copy()
	super._activate()
