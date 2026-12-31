class_name Lv1RotarySwitch
extends InspectPoint
## CPhO 42 复 T6 第 (2) 问「冲量激发章动」击锤：
## 趁小球 a 扫过正西准星时按 [E] 施加瞬时冲量，激发 θ(t)=θ₀+δ₀sin(ω₁t) 简谐章动；
## 由 L_z = I(θ)·ω = const，圆盘转速 ω(t) 周期性快慢交替，趁张角张到最大 θ_M 的慢速谷底冲过旋转地面！

func strike() -> Dictionary:
	var parent_n := get_parent()
	var lm := parent_n.get_node_or_null("RotaryLandmark") if parent_n != null else null
	if lm == null:
		return {"hit": false, "delta_amp": 0.0}
	var res: Dictionary = lm.call("try_strike")
	if bool(res.get("hit", false)):
		if is_inside_tree():
			var am := get_node_or_null("/root/AudioManager")
			if am != null:
				am.call("play_sfx", "confirm", -4.0)
		if bool(res.get("pumped", false)):
			lines = PackedStringArray(["顺势叠加！章动振幅变大，张开到极大角时圆盘会降得更慢！"])
		else:
			lines = PackedStringArray(["撞在了回摆半程，反而抵消了一部分章动——要趁细杆向外张开时顺势再敲！"])
	else:
		lines = PackedStringArray(["击空了！盯住正西准星圈，等小球 a 扫入高亮瞬间再按 [E] 施加冲量。"])
	return res

func _activate() -> void:
	strike()
	super._activate()
