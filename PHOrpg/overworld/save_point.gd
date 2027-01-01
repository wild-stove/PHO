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

## 设为 true 时自绘发光青色存档菱形立碑（用于未在近景 JSON 预画图标的新增存档点）
@export var draw_marker: bool = false
## 可选自定义存档文案（非空时覆盖默认地图吐槽）
@export var flavor_override: String = ""

var _ui: Node = null
var _gate := InputGate.new()
var _t: float = 0.0
var _was_inside: bool = false

func _ready() -> void:
	super()
	z_index = 4
	exited.connect(func(_a: Node) -> void: queue_redraw())
	# 站在区域里时如果 E 一直按着，不该算数 —— 必须先松开再按
	_gate.reset([INTERACT])

func _process(delta: float) -> void:
	super(delta)
	_t += delta
	var now_in := inside_count() > 0
	if not now_in:
		# 离开区域就复位，并强制重绘清除残留的 [E] 提示框
		_gate.tick(INTERACT, false)
		if _was_inside or draw_marker:
			queue_redraw()
		_was_inside = false
		return
	_was_inside = true
	queue_redraw()
	if _gate.pressed_edge(INTERACT):
		request_save()

func _draw() -> void:
	if draw_marker:
		# 与近景 styles.json 的 save_point 完全同款字符画（12×18 格，暖金色与青色门区分）
		var f_art := NpcVisual._font()
		var col := NearOverlay.kind_color("save_point")
		var pulse := 0.86 + 0.14 * sin(_t * 3.0)
		var c_draw := Color(col.r, col.g, col.b, pulse)
		const ROWS := [" ╔═╗ ", " ║◆║ ", " ╚═╝ ", "  │  "]
		const CW := 12.0
		const CH := 18.0
		var base_y := size.y * 0.5
		var top_y := base_y - float(ROWS.size()) * CH
		var x0 := -2.5 * CW
		for r in range(ROWS.size()):
			var line_s: String = ROWS[r]
			for ci in range(line_s.length()):
				var ch := line_s.substr(ci, 1)
				if ch == " ":
					continue
				draw_string(f_art, Vector2(x0 + float(ci) * CW, top_y + float(r + 1) * CH - 3.0),
					ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c_draw)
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
	draw_rect(Rect2(bx, by, bw, bh), Color(0.96, 0.82, 0.44, 0.92), false, 1.5)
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
	"lv1_plain": "* 风从东边吹过来。你站稳脚，先把进度记下来。",
	"lv1_rotary": "* 圆厅在慢慢转。你站在轴心附近，哪儿也没被甩出去。",
	"lv1_hub_shop": "* 「质心」的招牌就在旁边。你的重心，也稳了一点。",
	"lv1_inverted": "* 脚下在微微发抖。抖得够快，反而站得很稳。",
	"lv1_core_a": "* 方形的门就在前面。你停下来，保持了一会儿原状。",
	"lv1_h_virtual": "* 四周很安静，没有什么在推你。你想象自己挪了一点，又挪了回来。",
	"lv1_h_wing": "* 墙缝里的光很淡。你靠着墙坐了一会儿。",
	"lv1_h_circle": "* 圆心很亮。往哪个方向看，都是一样的。",
}

func request_save() -> bool:
	if _ui == null or not is_instance_valid(_ui):
		_ui = get_tree().get_first_node_in_group(UI_GROUP)
	if _ui == null:
		push_warning("SavePoint: 场景里没有 " + UI_GROUP + "（存档界面）")
		return false
	var mm := get_tree().get_first_node_in_group("map_manager")
	var mid := String(mm.current_map_id) if mm != null else ""
	var flavor := flavor_override
	if flavor == "" and SAVE_FLAVORS.has(mid):
		flavor = String(SAVE_FLAVORS[mid])
	if flavor != "":
		var bar := get_tree().get_first_node_in_group("world_cmd_bar")
		if bar != null and bar.has_method("show_toast"):
			bar.call("show_toast", flavor, Color("#f5d06f"), 3.2)
	save_requested.emit()
	_ui.call("begin_save")
	return true
