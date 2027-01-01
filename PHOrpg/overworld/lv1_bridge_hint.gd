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
		lines = PackedStringArray(["* 桥已经连上了。对岸有风吹过来。"])
	else:
		prompt = "[E] 检查断桥"
		lines = PackedStringArray(["* 桥还沉在下面。先踩左右两只飞轮把频率提上去，再拉中间的杠杆。"])

func _process(delta: float) -> void:
	_sync_copy()
	super(delta)

func _activate() -> void:
	_sync_copy()
	super._activate()
