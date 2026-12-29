class_name WorldTree
extends GlyphGrid
## 远景：**整棵树**（TreeSource 是唯一的源）。一个对象，跨图不销毁。
##
## 三条设计约束（见 ⟨PHO/地图设计_第0关.md⟩ 六点五）：
##   1. **横竖同比例** —— 都是 5 树格 / 格（用户定稿）。所以枝在远景里是**真的横枝**；
##      旧版横向 23.3 树格/格、纵向 0.515 树格/格，纵向被放大 68 倍，枝看起来是竖条纹。
##   2. **窗口式 + 预烘** —— 内容离线烘成字模网格（tools/bake_far.gd），
##      运行时只按窗口切片；换图换的是「切哪一段」，不再逐格生成。
##   3. **字小显远** —— 字符格 8x12、字号 10（地图是 12x18 / 16，正是 2/3 缩放）。
##
## 整体尺度：5600x2040 树格 / 5 = 1121x409 格 = 8968x4908 px ≈ 7 屏宽 x 6.8 屏高。
## 一屏看到 160x60 格 = 800x300 树格：树干（260 格宽）占屏约 1/3，枝一路伸到屏外。
##
## 切图时不是跳，而是**滑过去**（两轴同一个速度），跨过的是七段之间的**缺口**。

const STEP := 5.0                  ## 树格 / 格
const CELL := Vector2(8.0, 12.0)
const FONT_SIZE := 10
const UNIT_X := CELL.x / STEP      ## 1.6 px / 树格
const UNIT_Y := CELL.y / STEP      ## 2.4 px / 树格
## 预烘网格整幅尺寸（与 tools/bake_far.gd 必须一致）
const GRID_COLS := int(TreeSource.W / STEP) + 1
const GRID_ROWS := int(TreeSource.H / STEP) + 1
## 一次画多大：比一屏（160x60）多一点，省得边界上反复重建
const WINDOW_COLS := 176
const WINDOW_ROWS := 80
## 滑动速度（px/s）。一屏 720px 约 0.6 秒滑完。
const SLIDE_SPEED := 2600.0
## 地图内的视差系数与限幅（纵向刻意压低以防跳跃时与前景产生百叶窗频闪）。
const PARALLAX_X := 0.24
const PARALLAX_Y := 0.10
const PARALLAX_LIMIT := 220.0
## 每帧补几行。预烘后一行约 0.05ms，所以一次补 40 行，两三帧补满。
const PENDING_ROWS_PER_FRAME := 40
## 滑动期间每隔几帧才重建一次格缓存
const DIRTY_EVERY := 4

var shown_x: float = TreeSource.W * 0.5 * UNIT_X
var target_x: float = shown_x
var shown_y: float = TreeSource.H * 0.5 * UNIT_Y
var target_y: float = shown_y
var _window_x0: float = 0.0
var _window_y0: float = 0.0
var _win_c0: int = 0
var _pending_row: int = 999999
var _dirty_frames: int = 0
var _map_id: String = ""

func _ready() -> void:
	add_to_group("world_tree")
	if font == null:
		font = ThemeDB.fallback_font
	cell_size = CELL
	font_size = FONT_SIZE
	z_index = -100
	# 远景树叶层：低对比柔和深青碧（退居后景，杜绝与前景字符打架频闪）。
	color = Color(0.16, 0.44, 0.48, 0.36)
	# 横向把**窗口自己**居中（窗口是 WINDOW_COLS 格宽）。
	origin = Vector2(-float(WINDOW_COLS) * 0.5 * CELL.x, 0.0)
	window_for()

func _max_left() -> float:
	return maxf(float(TreeSource.W) * UNIT_X - float(WINDOW_COLS) * CELL.x, 0.0)

func _max_top() -> float:
	return maxf(float(TreeSource.H) * UNIT_Y - float(WINDOW_ROWS) * CELL.y, 0.0)

## 把窗口重定位到以 (shown_x, shown_y) 为中心（两者都是远景像素，已限幅）。
func window_for() -> void:
	_window_x0 = clampf(shown_x - float(WINDOW_COLS) * 0.5 * CELL.x, 0.0, _max_left())
	_window_y0 = clampf(shown_y - float(WINDOW_ROWS) * 0.5 * CELL.y, 0.0, _max_top())
	_win_c0 = clampi(int(round(_window_x0 / CELL.x)), 0, maxi(0, GRID_COLS - WINDOW_COLS))
	_lines.resize(WINDOW_ROWS)
	for row in range(WINDOW_ROWS):
		_lines[row] = ""
	_pending_row = 0
	_dirty_frames = 0
	set_text(_lines)
	_place()

## 切到某张图在树上的位置（**单位：树格**）。instant = 不走滑动。
func set_anchor(tree_x: float, tree_y: float, instant: bool = false) -> void:
	target_x = clampf(tree_x * UNIT_X, 0.0, _max_left())
	target_y = clampf(tree_y * UNIT_Y, 0.0, _max_top())
	if instant:
		shown_x = target_x
		shown_y = target_y
		window_for()

## **预烘网格**：整棵树的字模索引（由 tools/bake_far.gd 生成）。
## 采样口径与实时采样**完全一致**，只是把结果提前算好：
##   列 c -> 树 x = c * STEP + STEP/2 ；行 r -> 树 y = r * STEP + STEP/2
const FAR_PATH := "res://overworld/far_grid.bin"
const FAR_MAGIC := 0x50484F46
static var _far_data := PackedByteArray()
static var _far_table := ""
static var _far_cols := 0
static var _far_rows := 0
static var _far_step := 0.0
static var _far_ready := false

static func load_far() -> void:
	if _far_ready:
		return
	_far_ready = true
	var f := FileAccess.open(FAR_PATH, FileAccess.READ)
	if f == null:
		return
	if f.get_32() != FAR_MAGIC:
		return
	_far_cols = f.get_32()
	_far_rows = f.get_32()
	_far_step = float(f.get_32()) / 1000.0
	var tw := f.get_32()
	var th := f.get_32()
	var tlen := f.get_32()
	_far_table = f.get_buffer(tlen).get_string_from_utf8()
	_far_data = f.get_buffer(_far_cols * _far_rows)
	# 树尺寸或步长变了 -> 网格作废（宁可回退实时算，也不要画一棵不对的树）
	if tw != TreeSource.W or th != TreeSource.H or not is_equal_approx(_far_step, STEP):
		_far_data = PackedByteArray()
		push_warning("far_grid.bin 与当前树/步长不符，回退实时采样；请重跑 tools/bake_far.gd")

## 一行的一段：从预烘网格切片（0 = 空）
static func far_row(r: int, c0: int, n: int) -> String:
	c0 = clampi(c0, 0, maxi(0, _far_cols - n))
	var base := r * _far_cols + c0
	var parts := PackedStringArray()
	parts.resize(n)
	for c in range(n):
		var g: int = _far_data[base + c]
		parts[c] = " " if g == 0 else _far_table.substr(g - 1, 1)
	return "".join(parts)

## 以 far 像素给的 y 取一行（窗口列由 _win_c0 决定）。
func content_row(y_px: float) -> String:
	load_far()
	var r := clampi(int(round(y_px / CELL.y)), 0, maxi(0, _far_rows - 1))
	if _far_data.size() > 0:
		return far_row(r, _win_c0, WINDOW_COLS)
	# ---- 回退（没有预烘时）：实时采样，慢但不会崩 ----
	var ty := y_px / UNIT_Y
	var out := ""
	for c in range(WINDOW_COLS):
		out += TreeSource.char_at(float(_win_c0 + c) * STEP + STEP * 0.5, ty)
	return out

func _place() -> void:
	var vp := get_viewport_rect().size
	var raw := Vector2(vp.x * 0.5, vp.y * 0.5) \
		+ Vector2(_window_x0 - shown_x, _window_y0 - shown_y) + _parallax_offset()
	position = Vector2(round(raw.x), round(raw.y))

## 玩家在**当前地图内**的位移带来的视差滚动。
## **这是设计要求**（⟨PHO/技术路线_v2.md⟩ 五点十二）：远景在玩家移动时也要错动，两轴都做。
##   1. 空指针防护：拿不到玩家或当前地图时返回零。
##   2. 横向限幅：远景是 7 屏宽的巨幅，玩家在图内走几步不该把它推出去。
##   3. 与「切图滑动」是两件事：滑动由 shown/target 驱动（一次性、大位移），
##      视差由玩家位移驱动（持续、小位移），两者**相加**，互不覆盖。
func _parallax_offset() -> Vector2:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return Vector2.ZERO
	var mm := get_tree().get_first_node_in_group("map_manager")
	if mm == null or mm.current_map == null:
		return Vector2.ZERO
	var origin: Vector2 = mm.current_map.global_position
	# p 来自 get_first_node_in_group()，是无类型的 Node —— 必须显式标注，
	# 否则 "Cannot infer the type of d" 直接是解析错误（游戏启动就 break）。
	var d: Vector2 = p.global_position - origin
	var off := Vector2(-d.x * PARALLAX_X, -d.y * PARALLAX_Y)
	return Vector2(
		clampf(off.x, -PARALLAX_LIMIT, PARALLAX_LIMIT),
		clampf(off.y, -PARALLAX_LIMIT, PARALLAX_LIMIT))

func _process(delta: float) -> void:
	# 跟着当前地图在树上的位置走（两轴）
	var mm := get_tree().get_first_node_in_group("map_manager")
	if mm != null and String(mm.current_map_id) != _map_id:
		_map_id = String(mm.current_map_id)
		var c := Vector2(float(TreeSource.W) * 0.5, float(TreeSource.H) * 0.5)
		if TreeSource.MAP_CENTER.has(_map_id):
			c = TreeSource.MAP_CENTER[_map_id]
		set_anchor(c.x, c.y)
	# 滑动：两轴同一个速度，斜着滑过去
	var step := SLIDE_SPEED * delta
	if not is_equal_approx(shown_x, target_x):
		var dx := target_x - shown_x
		shown_x += dx if absf(dx) <= step else signf(dx) * step
	if not is_equal_approx(shown_y, target_y):
		var dy := target_y - shown_y
		shown_y += dy if absf(dy) <= step else signf(dy) * step
	# 分片重建：每帧补几行
	if _pending_row < WINDOW_ROWS:
		var last: int = mini(WINDOW_ROWS, _pending_row + PENDING_ROWS_PER_FRAME)
		for row in range(_pending_row, last):
			_lines[row] = content_row(_window_y0 + float(row) * CELL.y)
		_pending_row = last
		# **不要每帧 set_text**：它内部会重建整张格缓存。直接改 _lines，
		# 格缓存每 DIRTY_EVERY 帧才重建一次，算完时必重建。
		_dirty_frames += 1
		if _dirty_frames >= DIRTY_EVERY or _pending_row >= WINDOW_ROWS:
			_dirty_frames = 0
			_rebuild_cells()
			queue_redraw()
	# 位置离开窗口中段就重建
	var half_w := float(WINDOW_ROWS) * 0.5 * CELL.y
	var half_c := float(WINDOW_COLS) * 0.5 * CELL.x
	if absf(shown_y - (_window_y0 + half_w)) > half_w * 0.5 \
			or absf(shown_x - (_window_x0 + half_c)) > half_c * 0.5:
		window_for()
	else:
		_place()
