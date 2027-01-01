class_name Lv1RouteLockTrigger
extends TriggerArea
## 第 1 关双线不可逆锁定触发区：
## - 主线（lv1_rotary 入口）：锁定 Progress.lv1_route = "main"，回平原草丛缝隙永久合拢；
## - 隐藏线（lv1_h_virtual 入口 / a 告别后）：锁定 Progress.lv1_route = "hidden"，身后西门永久合拢。

@export var route_to_lock: String = "main"

func _ready() -> void:
	super()
	if not triggered.is_connected(_on_lock_triggered):
		triggered.connect(_on_lock_triggered)

func _on_lock_triggered(_agent: Node) -> void:
	if Progress.lock_lv1_route(route_to_lock):
		var parent_n := get_parent()
		if parent_n != null:
			var scen := parent_n.get_node_or_null("Scenery")
			if scen != null and scen.has_method("queue_redraw"):
				scen.call("queue_redraw")
