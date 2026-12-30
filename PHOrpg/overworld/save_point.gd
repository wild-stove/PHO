class_name SavePoint
extends TriggerArea
## 存档点：触发区域的一个**子类**。和 Portal / BattleTrigger 同级。
##
## **走进去不会自动存** —— 站在里面按 E 才唤出存档界面，由玩家自己选槽位。
## 按 §2.8：代码不弹任何系统提示；「按 E」的引导属于关卡美术的事。
##
## 它是被动的：只负责「谁站在里面 + 什么时候按了 E」，存到哪由 SaveUI 决定。

signal save_requested()

const INTERACT := "interact"
const UI_GROUP := "save_ui"

var _ui: Node = null
var _gate := InputGate.new()
var _t: float = 0.0

func _ready() -> void:
	super()
	# 站在区域里时如果 E 一直按着，不该算数 —— 必须先松开再按
	_gate.reset([INTERACT])

func _process(delta: float) -> void:
	super(delta)
	_t += delta
	if inside_count() <= 0:
		# 离开区域就复位：回来必须重新按一次
		_gate.tick(INTERACT, false)
		queue_redraw()
		return
	queue_redraw()
	if _gate.pressed_edge(INTERACT):
		request_save()

func _draw() -> void:
	if inside_count() <= 0:
		return
	var f := NpcVisual._font()
	var hint := "[E] 存档"
	var w := f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var bob := sin(_t * 4.2) * 2.5
	var bw := w + 20.0
	var bh := 24.0
	var bx := -bw * 0.5
	var by := -size.y * 0.5 - 26.0 + bob
	draw_rect(Rect2(bx, by, bw, bh), Color(0.05, 0.08, 0.14, 0.88), true)
	draw_rect(Rect2(bx, by, bw, bh), Color(0.37, 0.95, 0.90, 0.92), false, 1.5)
	draw_string(f, Vector2(bx + 10.0, by + 17.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.98, 1.0, 1.0))

func is_player_inside() -> bool:
	return inside_count() > 0

const SAVE_FLAVORS := {
	"lv0_root": "* 树根很安静。你觉得自己还能再寻思一会儿。",
	"lv0_lower": "* lim 的气息还留在附近。你决定先把进度记下来。",
	"lv0_mid": "* 圆辅导的招牌在头顶闪。你觉得自己不需要报班。",
	"lv0_upper": "* 果实的光从上面照下来。离顶端，只剩最后一段了。",
	"lv0_branch_matrix": "* 灯光被排成了整齐的格子。你的思绪，也整齐了一点。",
	"lv0_branch_grad": "* 每个方向都在变化。你找到了一块平地。",
	"lv0_branch_epsdelta": "* 不管误差多小，你都能把它控制住。至少现在可以。",
	"lv0_branch_contour": "* 绕了一圈，你又回到了这里。这一次，不太一样。",
}

func request_save() -> bool:
	if _ui == null or not is_instance_valid(_ui):
		_ui = get_tree().get_first_node_in_group(UI_GROUP)
	if _ui == null:
		push_warning("SavePoint: 场景里没有 " + UI_GROUP + "（存档界面）")
		return false
	var mm := get_tree().get_first_node_in_group("map_manager")
	var mid := String(mm.current_map_id) if mm != null else ""
	if SAVE_FLAVORS.has(mid):
		var bar := get_tree().get_first_node_in_group("world_cmd_bar")
		if bar != null and bar.has_method("show_toast"):
			bar.call("show_toast", String(SAVE_FLAVORS[mid]), Color("#5ef2e6"), 3.2)
	save_requested.emit()
	_ui.call("begin_save")
	return true
