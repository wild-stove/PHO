class_name ShopPoint
extends TriggerArea
## 培训机构门店交互点（与 SavePoint 同级）：走近按 E 打开商店。
## 自带字符招牌绘制（第 0 关中层树冠：「圆辅导」）。

const INTERACT := "interact"
const UI_GROUP := "shop_ui"

@export var shop_name: String = "圆辅导"
@export var tagline: String = "同学，这水平得报个冲刺班。"
## 室内柜台模式：不再画室外招牌框，仅在玩家走近柜台前显示醒目的 [E] 购买碎片 提示
@export var interior_counter_mode: bool = false

const TAGLINE_POOL := [
	"同学，你这水平得报个冲刺班。",
	"办卡吗？充三千，送五张卷。",
	"我们这儿保过。没过的话，明年免费再学一遍。",
	"隔壁那家？他们的老师都是从我们这儿出去的。",
	"碎片要几块？现在下单，送一套押题卷。",
]

const TAGLINE_POOL_COM := [
	"同学来啦？力学是地基。地基不牢，碎片来凑。",
	"我们只卖碎片。函数？那得你自己去拿。",
	"报名吗？我们的学员，重心都很稳。",
]

var _ui: Node = null
var _gate := InputGate.new()
var _tagline_idx: int = 0

func _ready() -> void:
	super()
	_gate.reset([INTERACT])
	queue_redraw()

func _process(delta: float) -> void:
	super(delta)
	if interior_counter_mode:
		queue_redraw()
	if inside_count() <= 0:
		_gate.tick(INTERACT, false)
		return
	if _gate.pressed_edge(INTERACT):
		open_shop()

func open_shop() -> bool:
	if _ui == null or not is_instance_valid(_ui):
		_ui = get_tree().get_first_node_in_group(UI_GROUP)
	if _ui == null:
		push_warning("ShopPoint: 场景里没有 " + UI_GROUP)
		return false
	var line := tagline
	if interior_counter_mode and shop_name != "质心":
		if Progress.coupons <= 0:
			line = "没卷了？多去理解几个，卷自然就有了。"
		elif not TAGLINE_POOL.is_empty():
			line = String(TAGLINE_POOL[_tagline_idx % TAGLINE_POOL.size()])
			_tagline_idx += 1
	elif shop_name == "质心":
		if Progress.coupons <= 0:
			line = "没卷了？外面转一圈再来，卷会有的。"
		elif not TAGLINE_POOL_COM.is_empty():
			line = String(TAGLINE_POOL_COM[_tagline_idx % TAGLINE_POOL_COM.size()])
			_tagline_idx += 1
	_ui.call("begin_shop", shop_name, line)
	return true

func _draw() -> void:
	var f := NpcVisual._font()
	if interior_counter_mode:
		if inside_count() <= 0:
			return
		var hint := "[E] 购买碎片"
		var w := f.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var pill := Rect2(-w * 0.5 - 10.0, -34.0, w + 20.0, 24.0)
		draw_rect(pill, Color("#1d57a6"), true)
		draw_rect(pill, Color("#ffe352"), false, 1.5)
		_draw_c(f, Vector2(0.0, -22.0), hint, 13, Color("#ffffff"))
		return
	var gold := Color("#ffcb57")
	var cyan := Color("#5ef2e6")
	var ivory := Color("#f2e6c9")
	# 门店招牌外框与玻璃门（紧凑贴合平台顶面）
	var box := Rect2(-52.0, -34.0, 104.0, 70.0)
	draw_rect(box, Color(0.05, 0.06, 0.14, 0.88), true)
	draw_rect(box, gold, false, 2.0)
	draw_line(Vector2(-48.0, -6.0), Vector2(48.0, -6.0), Color(gold.r, gold.g, gold.b, 0.65), 1.5)
	_draw_c(f, Vector2(0.0, -20.0), shop_name, 16, gold)
	_draw_c(f, Vector2(0.0, 12.0), "▓▓ 培优 ▓▓", 12, cyan)
	_draw_c(f, Vector2(0.0, 28.0), "[E] 进店", 11, ivory)

func _draw_c(f: Font, center: Vector2, text: String, fsize: int, col: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	draw_string(f, Vector2(center.x - w * 0.5, center.y + float(fsize) * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
