class_name WorldTree
extends GlyphGrid
## 远景：**整棵树**（TreeSource 是唯一的源）。一个对象，跨图不销毁。
##
## 三条设计约束（见 ⟨PHO/地图设计_第0关.md⟩ 六点五）：
##   1. **窗口式 + 预烘** —— 内容**离线烘成字模网格**（tools/bake_far.gd），
##      运行时只按窗口切片；位置变化换的是「切哪一段」，不再逐格生成。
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
## 分片重建：已经算到第几行。>= WINDOW_ROWS 表示这一窗算完了。
var _pending_row: int = 999999
## 每帧补几行。整窗 120 行。
## 历史：content_row 单次 26ms（240 格 x 110us/格）-> 每帧 8 行 = 210ms/帧 = 9 FPS。
## 现在远景走**预烘网格**，一行约 0.1ms，所以一次补 40 行（约 4ms/帧），三帧补满。
const PENDING_ROWS_PER_FRAME := 40
## 滑动期间每隔几帧才重建一次格缓存（见 _process 里的说明）
const DIRTY_EVERY := 4
var _dirty_frames: int = 0
var _map_id: String = ""

func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	cell_size = CELL
	font_size = FONT_SIZE
	z_index = -100
	# **压暗**：远景是「远处」，不能和地图抢注意力。
	color = Color(0.45, 0.52, 0.45, 0.35)
	# 横向把**远景自己**居中：它是 FAR_COLS 格宽，不是树格数宽。
	# （旧版写成 TreeSource.W * CELL.x = 5600 * 8 = 44800px，把整层推到屏幕左边 2 万像素外，
	#   所以远景其实一直没被看见 —— 只是照样在每帧烧 CPU。）
	origin = Vector2(-float(FAR_COLS) * 0.5 * CELL.x, 0.0)
	window_for(shown_y)

## 把窗口重定位到以 center_y（像素）为中心。
func window_for(center_y: float) -> void:
	var max_top := maxf(float(TreeSource.H) * UNIT_PX - float(WINDOW_ROWS) * CELL.y, 0.0)
	_window_y0 = clampf(center_y - float(WINDOW_ROWS) * 0.5 * CELL.y, 0.0, max_top)
	# **分片重建**（关键修复）：
	# 整窗一次算 = WINDOW_ROWS x FAR_COLS = 120 x 240 = 28800 次 char_at ≈ 264ms。
	# 而**滑动时 window_for 会反复触发**（一次滑动约 7 次），
	# 于是整个滑动冻住 1~2 秒 —— 用户实测 FPS 直接掉到 0，且这就是那块平底。
	# （我一度以为"一次重建不等于每帧重建"，那是误判：滑动期间它是**反复**发生的。）
	# 现在每帧只算 PENDING_ROWS_PER_FRAME 行，滑过去的过程里画面逐行补上，不再冻结。
	_lines.resize(WINDOW_ROWS)
	for row in range(WINDOW_ROWS):
		_lines[row] = ""
	_pending_row = 0
	_dirty_frames = 0
	set_text(_lines)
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

## **预烘网格**：整棵树的字模索引（由 tools/bake_far.gd 生成）。
## 采样口径与旧版逐格 char_at **完全一致**，只是把结果提前算好：
##   列 c -> 树 x = c * W/FAR_COLS ；行 r -> 树 y = r * CELL.y / UNIT_PX
## 于是运行时只做「切片 + 查表」：每格从 5~110us 降到约 0.2us，且与 part 无关。
const FAR_PATH := "res://overworld/far_grid.bin"
const FAR_MAGIC := 0x50484F46
static var _far_data := PackedByteArray()
static var _far_table := ""
static var _far_cols := 0
static var _far_rows := 0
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
	var tw := f.get_32()
	var th := f.get_32()
	var tlen := f.get_32()
	_far_table = f.get_buffer(tlen).get_string_from_utf8()
	_far_data = f.get_buffer(_far_cols * _far_rows)
	# 树改了尺寸 -> 网格作废（宁可回退实时算，也不要画一棵不存在的树）
	if tw != TreeSource.W or th != TreeSource.H:
		_far_data = PackedByteArray()
		push_warning("far_grid.bin 与当前树不符，回退实时采样；请重跑 tools/bake_far.gd")

## 一行：从预烘网格切片（0 = 空）
static func far_row(r: int) -> String:
	var base := r * _far_cols
	var parts := PackedStringArray()
	parts.resize(_far_cols)
	for c in range(_far_cols):
		var g: int = _far_data[base + c]
		parts[c] = " " if g == 0 else _far_table.substr(g - 1, 1)
	return "".join(parts)

func content_row(y_px: float) -> String:
	load_far()
	if _far_data.size() > 0:
		return far_row(clampi(int(round(y_px / CELL.y)), 0, _far_rows - 1))
	# ---- 回退（没有预烘时）：实时采样，慢但不会崩 ----
	var ty := y_px / UNIT_PX
	var stride := float(TreeSource.W) / float(FAR_COLS)
	var out := ""
	for c in range(FAR_COLS):
		out += TreeSource.char_at(float(c) * stride, ty)
	return out

func _place() -> void:
	var vp := get_viewport_rect().size
	position = Vector2(vp.x * 0.5, vp.y * 0.5 + (_window_y0 - shown_y)) + _parallax_offset()

## 玩家在**当前地图内**的位移带来的视差滚动。
##
## **这是设计要求**（见 ⟨PHO/技术路线_v2.md⟩ 五点十二）：远景在玩家移动时也要错动。
## 之前只做了纵向，横向没有。现在两轴都做。
##
## 几点必须注意：
##   1. **空指针防护**：拿不到玩家或当前地图时返回零，不能让 position 算出离谱值。
##      旧版没有这层保护：current_map 为 null 时会按「玩家绝对坐标」算，
##      直接是一个巨大的偏移。
##   2. **横向要限幅**：远景是 52 屏宽的巨树，玩家在图内走几步不该把它推出去。
##      视差只负责「层与层的空间关系读起来一致」，不该变成位移。
##   3. **与「切图滑动」是两件事**：滑动由 shown_y/target_y 驱动（一次性、大位移），
##      视差由玩家位移驱动（持续、小位移），两者**相加**，互不覆盖。
const PARALLAX_LIMIT := 220.0   ## 视差偏移的绝对值上限（像素）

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
	var off := Vector2(-d.x, -d.y) * PARALLAX
	# 往上爬 -> 树在屏幕上往下走；往右走 -> 树往左走。两轴同号，读起来才一致。
	return Vector2(
		clampf(off.x, -PARALLAX_LIMIT, PARALLAX_LIMIT),
		clampf(off.y, -PARALLAX_LIMIT, PARALLAX_LIMIT))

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
	# 分片重建：每帧补几行（见 window_for 的说明）
	if _pending_row < WINDOW_ROWS:
		var last: int = mini(WINDOW_ROWS, _pending_row + PENDING_ROWS_PER_FRAME)
		for row in range(_pending_row, last):
			_lines[row] = content_row(_window_y0 + float(row) * CELL.y)
		_pending_row = last
		# **不要每帧 set_text**：它内部会重建整张格缓存（120x240 = 28800 格扫描），
		# 实测滑动期间每帧一次 = 75ms/帧，帧率只有 9。
		# 直接改 _lines，格缓存每 DIRTY_EVERY 帧才重建一次，算完时必重建。
		_dirty_frames += 1
		if _dirty_frames >= DIRTY_EVERY or _pending_row >= WINDOW_ROWS:
			_dirty_frames = 0
			_rebuild_cells()
			queue_redraw()
	# 位置离开窗口中段就重建（一次滑动约 7 次）
	var half_win := float(WINDOW_ROWS) * 0.5 * CELL.y
	if absf(shown_y - (_window_y0 + half_win)) > half_win * 0.5:
		window_for(shown_y)
	else:
		_place()
