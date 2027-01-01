class_name Lv1ACameo
extends InspectPoint
## 第 1 关主线/隐藏线「a 短暂现身」一次性过场节点：
## 交互完成后记录 event_flag、可选锁定路线（main/hidden），并立即退场消失（读档/切图后不再重复出现）。

@export var event_flag: String = ""
@export var lock_route: String = ""

func _ready() -> void:
	super()
	if event_flag != "" and Progress.count(event_flag) > 0:
		enabled = false
		visible = false

func _activate() -> void:
	if event_flag != "":
		Progress.bump(event_flag)
	if lock_route != "":
		if Progress.lock_lv1_route(lock_route):
			var parent_n := get_parent()
			if parent_n != null:
				var scen := parent_n.get_node_or_null("Scenery")
				if scen != null and scen.has_method("queue_redraw"):
					scen.call("queue_redraw")
	if is_inside_tree():
		super._activate()
	enabled = false
	visible = false
	queue_redraw()
