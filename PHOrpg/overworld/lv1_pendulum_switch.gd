class_name Lv1PendulumSwitch
extends InspectPoint
## 41 复 T1「调摆长 l=g/ω² 反相吸振」交互控制台：
## 按 [E] 在 l₁（偏短） / l₂ = g/ω²（反相吸振稳楼） / l₃（偏长）之间循环切换，
## 实时驱动 DamperLandmark.pendulum_mode 并反馈物理现象。

const MODE_LINES := {
	0: "（摆长 l₁ · 偏短）单摆固有频率高于风载，楼架仍在受迫晃动。",
	1: "（摆长 l₂ = g/ω² · 调谐）单摆与风载反相吸振，楼架振幅归零，风压显著减弱。",
	2: "（摆长 l₃ · 偏长）单摆相位滞后，楼架仍在受迫晃动。",
}

func cycle_mode() -> int:
	var damper := get_parent().get_node_or_null("DamperLandmark") if get_parent() != null else null
	var cur := int(damper.get("pendulum_mode")) if damper != null else 0
	var nxt := (cur + 1) % 3
	if damper != null:
		damper.set("pendulum_mode", nxt)
		if damper is CanvasItem:
			(damper as CanvasItem).queue_redraw()
	lines = PackedStringArray([String(MODE_LINES[nxt])])
	return nxt

func _activate() -> void:
	cycle_mode()
	super._activate()
