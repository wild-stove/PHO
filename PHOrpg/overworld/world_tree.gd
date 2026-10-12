class_name WorldTree
extends GlyphGrid
## 远景：**整棵树**（TreeSource 是唯一的源）。一个对象，跨图不销毁。
##
## 三条设计约束（见 ⟨PHO/地图设计_第0关.md⟩ 六点五）：
##   1. **窗口式** —— 只生成可见那一段；位置变化时换的是「画哪一段」。
##      整棵树 260x2040 格若一次生成是五十多万字符，跑不动。
##   2. **字小显远** —— 字符格 8x12、字号 10（地图是 12x18 / 16，正是 2/3 缩放）。
##   3. **树大显大** —— 整棵树 2040 格 x 12px = 24480px，1:1 不缩小。
##
## 切图时不是跳，而是**滑过去**，而且跨过的是七段之间的**缺口**（那是不玩的树）——
## 玩家亲眼看见一大段自己没走过的树掠过去，这就是「有部分距离被跳过」。

## 树坐标 -> 远景像素。1 树格 = 12px 高（地图里是 18px，正好 2/3）。
const UNIT_PX := 23.3      # 与横向跨步一致（5600/240），形状才不被压扁
const CELL := Vector2(8.0, 12.0)
const FONT_SIZE := 10
## 窗口高两屏：只画一屏的话滑动时每一行都要重建，太频。
const WINDOW_ROWS := 120
## 滑动速度（px/s）。
const SLIDE_SPEED := 9000.0
## 地图内的视差系数。
const PARALLAX := 0.35

var shown_y: float = TreeSource.H * 0.5 * UNIT_PX
var target_y: float = TreeSource.H * 0.5 * UNIT_PX
var _window_y0: float = 0.0
var _map_id: String = ""

func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	cell_size = CELL
	font_size = FONT_SIZE
	z_index = -100
	# **压暗**：远景是「远处」，不能和地图抢注意力。
	color = Color(0.45, 0.52, 0.45, 0.35)
	# 列 0 对准树的最左缘，横向把树居中
	origin = Vector2(-float(TreeSource.W) * 0.5 * CELL.x, 0.0)
	window_for(shown_y)

## 把窗口重定位到以 center_y（像素）为中心。
func window_for(center_y: float) -> void:
	var max_top := maxf(float(TreeSource.H) * UNIT_PX - float(WINDOW_ROWS) * CELL.y, 0.0)
	_window_y0 = clampf(center_y - float(WINDOW_ROWS) * 0.5 * CELL.y, 0.0, max_top)
	var lines: Array = []
	for row in range(WINDOW_ROWS):
		lines.append(content_row(_window_y0 + float(row) * CELL.y))
	set_text(lines)
	_place()

## 切到某张图的高度。instant = 不走滑动。
func set_anchor(tree_y_px: float, instant: bool = false) -> void:
	target_y = clampf(tree_y_px, 0.0, float(TreeSource.H) * UNIT_PX)
	if instant:
		shown_y = target_y
		window_for(shown_y)

## 一整行：向 TreeSource 取样。**明暗是 TreeSource 算的**（按到表面的距离），不是撒的。
## 远景画多少列。树有 5600 格宽，逐列取样 = 每行 5600 次调用、120 行 67 万次 ——
## 实测一次重建要 3650ms，根本跑不动。所以远景**跨步取样**：
## 一列代表 stride 格树，于是整棵树的宽度能压进一屏，
## 而且「树有多高多宽」一眼看得出（远景的职责就是回答「我在哪」）。
const FAR_COLS := 240

func content_row(y_px: float) -> String:
	var ty := y_px / UNIT_PX
	var stride := float(TreeSource.W) / float(FAR_COLS)
	var out := ""
	for c in range(FAR_COLS):
		out += TreeSource.char_at(float(c) * stride, ty)
	return out

func _place() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(vp.x * 0.5, vp.y * 0.5 + (_window_y0 - shown_y) + _local_scroll())

## 玩家在**当前地图内**的纵向位移带来的滚动。往上爬 -> 树在屏幕上往下走。
func _local_scroll() -> float:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return 0.0
	var mm := get_tree().get_first_node_in_group("map_manager")
	var mid := 0.0
	if mm != null and mm.current_map != null:
		mid = mm.current_map.global_position.y
	return -((p.global_position.y - mid) * PARALLAX)

func _process(delta: float) -> void:
	# 跟着当前地图走
	var mm := get_tree().get_first_node_in_group("map_manager")
	if mm != null and String(mm.current_map_id) != _map_id:
		_map_id = String(mm.current_map_id)
		var b := TreeSource.bands()
		if b.has(_map_id):
			var r: Vector2 = b[_map_id]
			set_anchor((r.x + r.y * 0.5) * UNIT_PX)
	# 滑动
	if not is_equal_approx(shown_y, target_y):
		var step := SLIDE_SPEED * delta
		if absf(target_y - shown_y) <= step:
			shown_y = target_y
		else:
			shown_y += signf(target_y - shown_y) * step
	# 位置离开窗口中段就重建（一次滑动约 7 次）
	var half_win := float(WINDOW_ROWS) * 0.5 * CELL.y
	if absf(shown_y - (_window_y0 + half_win)) > half_win * 0.5:
		window_for(shown_y)
	else:
		_place()
