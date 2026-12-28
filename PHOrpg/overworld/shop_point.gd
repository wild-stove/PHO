class_name ShopPoint
extends TriggerArea
## 培训机构门店交互点（与 SavePoint 同级）：走近按 E 打开商店。
## 自带字符招牌绘制（第 0 关中层树冠：「圆辅导」）。

const INTERACT := "interact"
const UI_GROUP := "shop_ui"

@export var shop_name: String = "圆辅导"
@export var tagline: String = "同学，这水平得报个冲刺班。"

var _ui: Node = null
var _gate := InputGate.new()

func _ready() -> void:
	super()
	_gate.reset([INTERACT])
	queue_redraw()

func _process(delta: float) -> void:
	super(delta)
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
	_ui.call("begin_shop", shop_name, tagline)
	return true

func _draw() -> void:
	var f := NpcVisual._font()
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
