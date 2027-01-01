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
				am.call("play_sfx", "lv1_striker_hit" if bool(res.get("pumped", false)) else "lv1_striker_miss", -4.0)
		if bool(res.get("pumped", false)):
			lines = PackedStringArray(["* 锤子顺着摆动敲了上去。振幅变大了，慢下来的那一段更长了。"])
		else:
			lines = PackedStringArray(["* 锤子撞在它回摆的半路上。振幅反而小了。"])
	else:
		if is_inside_tree():
			var am2 := get_node_or_null("/root/AudioManager")
			if am2 != null:
				am2.call("play_sfx", "lv1_striker_miss", -5.0)
		lines = PackedStringArray(["* 锤子落了空。小球 a 不在正西的准星里。"])
	return res

func _activate() -> void:
	strike()
	super._activate()
