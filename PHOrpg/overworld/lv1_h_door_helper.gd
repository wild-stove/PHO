class_name Lv1HDoorHelper
extends RefCounted
## 隐藏线室内「地图内部内嵌门洞」统一绘制工具（支持 N 北墙拱门 / S 南切面下行门阶 / W 西墙内凹门洞）。
## 用于替代边缘出界切图，让发夹折返与内部门洞在 Top-Down 3/4 实心流形室内清晰可读。

const C_FRAME_HI := Color("#efe8ff")
const C_FRAME_MID := Color("#7857a8")
const C_FRAME_DARK := Color("#351f4f")
const C_VOID := Color("#06040d")
const C_STEP_1 := Color("#383852")
const C_STEP_2 := Color("#211f36")
const C_STEP_3 := Color("#0e0b1c")
const C_GLOW := Color("#b892ff")
const C_LOCK_BAR := Color("#4e4266")


## 绘制北墙内嵌拱门（rect 为门洞在北墙立面上的矩形，底边紧贴可行走地板北沿）
static func draw_north_door(canvas: CanvasItem, rect: Rect2, sealed: bool = false) -> void:
	# 外石框（顶拱眉 + 左右门柱）
	var outer := Rect2(rect.position - Vector2(10.0, 10.0), rect.size + Vector2(20.0, 10.0))
	canvas.draw_rect(outer, C_FRAME_DARK, true)
	canvas.draw_rect(Rect2(outer.position, Vector2(outer.size.x, 8.0)), C_FRAME_MID, true)
	canvas.draw_rect(Rect2(outer.position, Vector2(outer.size.x, 3.0)), C_FRAME_HI, true)
	canvas.draw_rect(Rect2(outer.position.x, outer.position.y + 8.0, 10.0, outer.size.y - 8.0), C_FRAME_MID, true)
	canvas.draw_rect(Rect2(outer.end.x - 10.0, outer.position.y + 8.0, 10.0, outer.size.y - 8.0), C_FRAME_MID, true)
	# 门柱内侧高光细边
	canvas.draw_rect(Rect2(outer.position.x + 8.0, outer.position.y + 8.0, 2.0, outer.size.y - 8.0), C_FRAME_HI * Color(1, 1, 1, 0.55), true)
	canvas.draw_rect(Rect2(outer.end.x - 10.0, outer.position.y + 8.0, 2.0, outer.size.y - 8.0), C_FRAME_HI * Color(1, 1, 1, 0.55), true)

	# 门洞深黑通道（自底向上逐层加深）
	canvas.draw_rect(rect, C_VOID, true)
	if not sealed:
		canvas.draw_rect(Rect2(rect.position.x, rect.end.y - 18.0, rect.size.x, 18.0), C_STEP_2, true)
		canvas.draw_rect(Rect2(rect.position.x, rect.end.y - 8.0, rect.size.x, 8.0), C_STEP_1, true)
		# 门槛微光与地板石槛
		canvas.draw_rect(Rect2(rect.position.x - 6.0, rect.end.y, rect.size.x + 12.0, 10.0), Color("#6a6b8a"), true)
		canvas.draw_rect(Rect2(rect.position.x - 6.0, rect.end.y, rect.size.x + 12.0, 2.0), C_GLOW * Color(1, 1, 1, 0.7), true)
		canvas.draw_rect(Rect2(rect.position.x + 4.0, rect.end.y + 2.0, rect.size.x - 8.0, 14.0), C_GLOW * Color(1, 1, 1, 0.14), true)
	else:
		canvas.draw_rect(rect, C_LOCK_BAR, true)


## 绘制南切面内嵌出口门阶（rect 为门槛起向下 3 阶的矩形，顶边紧贴走廊南沿）
static func draw_south_door(canvas: CanvasItem, rect: Rect2, sealed: bool = false) -> void:
	var pier_w := 14.0
	# 左右石墩门柱（顶部亮切面 + 侧柱体）
	for side in [-1, 1]:
		var px := rect.position.x - pier_w if side == -1 else rect.end.x
		canvas.draw_rect(Rect2(px, rect.position.y - 6.0, pier_w, rect.size.y + 10.0), C_FRAME_DARK, true)
		canvas.draw_rect(Rect2(px, rect.position.y - 6.0, pier_w, 12.0), C_FRAME_MID, true)
		canvas.draw_rect(Rect2(px, rect.position.y - 6.0, pier_w, 3.0), C_FRAME_HI, true)
	# 顶部入口门槛亮线
	canvas.draw_rect(Rect2(rect.position.x, rect.position.y - 4.0, rect.size.x, 4.0), C_GLOW * Color(1, 1, 1, 0.65), true)
	# 3 级逐级暗沉的下行石阶（明确可读为向下穿行的内嵌门洞）
	var h3 := rect.size.y / 3.0
	if not sealed:
		canvas.draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, h3), C_STEP_1, true)
		canvas.draw_rect(Rect2(rect.position.x, rect.position.y + h3, rect.size.x, h3), C_STEP_2, true)
		canvas.draw_rect(Rect2(rect.position.x, rect.position.y + h3 * 2.0, rect.size.x, h3 + 2.0), C_VOID, true)
		for i in range(1, 3):
			var sy := rect.position.y + h3 * float(i)
			canvas.draw_rect(Rect2(rect.position.x + 2.0, sy, rect.size.x - 4.0, 2.0), C_FRAME_HI * Color(1, 1, 1, 0.45 - float(i) * 0.12), true)
		# 阶底柔紫指示微光 + 小三角箭头
		var cx := rect.get_center().x
		var cy := rect.position.y + h3 * 1.45
		canvas.draw_colored_polygon(
			PackedVector2Array([Vector2(cx - 8.0, cy - 4.0), Vector2(cx + 8.0, cy - 4.0), Vector2(cx, cy + 5.0)]),
			C_GLOW * Color(1, 1, 1, 0.72)
		)
	else:
		canvas.draw_rect(rect, C_LOCK_BAR, true)


## 绘制西墙内凹门洞（rect 为向西凹进岩壁的 3 列深 × 4 行高门洞矩形，右边紧贴走廊西沿）
static func draw_west_door(canvas: CanvasItem, rect: Rect2, sealed: bool = false) -> void:
	# 顶上门眉（横跨门洞顶部，带 3/4 立面感）
	var lintel := Rect2(rect.position.x - 4.0, rect.position.y - 18.0, rect.size.x + 12.0, 18.0)
	canvas.draw_rect(lintel, C_FRAME_DARK, true)
	canvas.draw_rect(Rect2(lintel.position, Vector2(lintel.size.x, 7.0)), C_FRAME_MID, true)
	canvas.draw_rect(Rect2(lintel.position, Vector2(lintel.size.x, 3.0)), C_FRAME_HI, true)
	# 底部石槛墩
	var sill := Rect2(rect.position.x - 4.0, rect.end.y, rect.size.x + 12.0, 10.0)
	canvas.draw_rect(sill, C_FRAME_DARK, true)
	canvas.draw_rect(Rect2(sill.position, Vector2(sill.size.x, 3.0)), C_FRAME_MID, true)

	# 门洞由东向西 3 阶逐级暗入虚空
	var w3 := rect.size.x / 3.0
	if not sealed:
		canvas.draw_rect(Rect2(rect.position.x, rect.position.y, w3, rect.size.y), C_VOID, true)
		canvas.draw_rect(Rect2(rect.position.x + w3, rect.position.y, w3, rect.size.y), C_STEP_2, true)
		canvas.draw_rect(Rect2(rect.position.x + w3 * 2.0, rect.position.y, w3, rect.size.y), C_STEP_1, true)
		# 门槛竖向亮边 + 向西指示小三角
		canvas.draw_rect(Rect2(rect.end.x - 2.0, rect.position.y, 4.0, rect.size.y), C_GLOW * Color(1, 1, 1, 0.65), true)
		var cx := rect.position.x + w3 * 1.65
		var cy := rect.get_center().y
		canvas.draw_colored_polygon(
			PackedVector2Array([Vector2(cx + 4.0, cy - 8.0), Vector2(cx + 4.0, cy + 8.0), Vector2(cx - 5.0, cy)]),
			C_GLOW * Color(1, 1, 1, 0.72)
		)
	else:
		canvas.draw_rect(rect, C_LOCK_BAR, true)
		canvas.draw_line(rect.position + Vector2(6, 6), rect.end - Vector2(6, 6), C_FRAME_HI * Color(1, 1, 1, 0.55), 2.0)
		canvas.draw_line(Vector2(rect.end.x - 6, rect.position.y + 6), Vector2(rect.position.x + 6, rect.end.y - 6), C_FRAME_HI * Color(1, 1, 1, 0.55), 2.0)


## 绘制东墙内凹门洞（rect 为向东凹进岩壁的 3 列深 × 4 行高门洞矩形，左边紧贴走廊东沿）
static func draw_east_door(canvas: CanvasItem, rect: Rect2, sealed: bool = false) -> void:
	var lintel := Rect2(rect.position.x - 8.0, rect.position.y - 18.0, rect.size.x + 12.0, 18.0)
	canvas.draw_rect(lintel, C_FRAME_DARK, true)
	canvas.draw_rect(Rect2(lintel.position, Vector2(lintel.size.x, 7.0)), C_FRAME_MID, true)
	canvas.draw_rect(Rect2(lintel.position, Vector2(lintel.size.x, 3.0)), C_FRAME_HI, true)
	var sill := Rect2(rect.position.x - 8.0, rect.end.y, rect.size.x + 12.0, 10.0)
	canvas.draw_rect(sill, C_FRAME_DARK, true)
	canvas.draw_rect(Rect2(sill.position, Vector2(sill.size.x, 3.0)), C_FRAME_MID, true)

	var w3 := rect.size.x / 3.0
	if not sealed:
		canvas.draw_rect(Rect2(rect.position.x, rect.position.y, w3, rect.size.y), C_STEP_1, true)
		canvas.draw_rect(Rect2(rect.position.x + w3, rect.position.y, w3, rect.size.y), C_STEP_2, true)
		canvas.draw_rect(Rect2(rect.position.x + w3 * 2.0, rect.position.y, w3, rect.size.y), C_VOID, true)
		canvas.draw_rect(Rect2(rect.position.x - 2.0, rect.position.y, 4.0, rect.size.y), C_GLOW * Color(1, 1, 1, 0.65), true)
		var cx := rect.position.x + w3 * 1.35
		var cy := rect.get_center().y
		canvas.draw_colored_polygon(
			PackedVector2Array([Vector2(cx - 4.0, cy - 8.0), Vector2(cx - 4.0, cy + 8.0), Vector2(cx + 5.0, cy)]),
			C_GLOW * Color(1, 1, 1, 0.72)
		)
	else:
		canvas.draw_rect(rect, C_LOCK_BAR, true)
