class_name Scenery
extends GlyphGrid
## 近景布景的**统一框架**：一份机制，七套配方。
##
## 机制管：字符画布、种子、尺寸、以及「树消失」的全局事实。
## 配方只管：**这一屏画什么字符**。
##
## 七套配方对应七类图（见 ⟨PHO/地图设计_第0关.md⟩ 六点五）：
##   根区      = 一整棵树（树干从画面顶垂到地面，基部散开成根）
##   树干段    = 两根粗树干条带贯穿整屏，**不封口**
##   低/中/高树冠 = 枝叶从密到无、漂浮符号从少到多
##   树枝段    = 上方横枝 + 下方渐淡
##   侧枝房间  = 四面包裹的枝叶
##
## **设计意图**：第一张图你还能看见一整棵树；之后你贴上去了，就再也看不全了。
## 近景一路失去「树」，而**远景**那棵完整的树负责回答「我在哪」。

enum Recipe { WHOLE_TREE, TRUNK, CANOPY_SPARSE, CANOPY_DENSE, CANOPY_SYMBOLS, BRANCH, BRANCH_END }

const GONE_COUNTER := "lv0_tree_gone"
## 漂浮符号用真字符 —— 游戏里本来就在用 ∫ ∂ Σ（敌人名也是它们），字体有。
const SYMBOLS := ["∫", "∂", "Σ", "∮", "∇", "i"]

@export var recipe: Recipe = Recipe.WHOLE_TREE
## 画布尺寸（格）。七套配方共用这两个数，所以每张图只要摆位置。
@export var grid_cols: int = 110
@export var grid_rows: int = 22
@export var seed_value: int = 20261010
## 树干半宽（WHOLE_TREE / TRUNK）。
@export var trunk_half: int = 3
## 侧枝残桩数（WHOLE_TREE）。
@export var branch_stubs: int = 7
## 树根行数（WHOLE_TREE）。
@export var root_rows: int = 5
## 枝叶团数（树冠 / 树枝 / 侧枝房间）。
@export var patches: int = 3
## 漂浮符号个数（树冠）。
@export var symbol_count: int = 2

## ---------------------------------------------------------------- 树窗口模式
##
## **树就是地图**（见 技术路线_v2 五点九）：不再自己程序化撒布景，而是直接向
## TreeSource 取样 —— 每张地图是整棵树的一个**裁切窗口**。
##
## 坐标天然对齐：TreeSource 是 1:1 的**树格**，而地图的字符格也是 1:1 的树格，
## 所以窗口里第 r 行就是树上第 (y0 + r) 行，不需要任何缩放换算。
##
## ⚠️ 网格要**比地图工程层大一圈**：摄像机会拍到可玩范围之外，
## 不外扩就会看到图被截断。规则（用户定稿）：**纵向永远要**；
## **横向只在有侧枝/树冠的地方要**（光秃树干段旁边本来就是空的，看到边没关系）。
@export var tree_mode: bool = false
@export var tree_map_id: String = ""

func _ready() -> void:
	add_to_group("scenery")
	if font == null:
		font = ThemeDB.fallback_font
	if tree_mode and color == Color.WHITE:
		# 近景树体基色：冷长春花蓝，与青碧远景、暖象牙平台、灰玫红结构形成冷暖平衡
		color = Color("#6073ad")
	if is_gone():
		# 树消失了，近景里属于树的部分跟着消失（和远景读同一个全局事实）
		visible = false
		return
	rebuild()

static func is_gone() -> bool:
	return Progress.count(GONE_COUNTER) > 0

## 近景编辑器加的格子（带颜色），由 _draw 覆盖画一遍 —— 游戏里因此能看出哪些是加的。
var _tinted: Array = []
static var _warned_missing: Dictionary = {}

func rebuild() -> void:
	var lines := compose()
	_tinted = []
	if tree_mode:
		# 近景编辑器导出的改动（样式块 + 单格）叠在树窗口字符之上
		var ov := NearOverlay.for_map(tree_map_id)
		var miss := ov.missing_styles()
		if not miss.is_empty() and not _warned_missing.has(tree_map_id):
			_warned_missing[tree_map_id] = true
			push_warning("近景：地图 %s 引用了找不到定义的样式 %s —— 这些改动不会显示（请在近景编辑器里点一次「保存全部」或「下载样式 JSON」再导入）" % [tree_map_id, str(miss)])
		_tinted = ov.apply(lines)
	set_text(lines)
	# Godot 的 draw_char 以文字基线 (baseline) 为 y=0 向上绘制，导致树窗口整体相对工程碰撞箱偏高 1 个字符格；
	# tree_mode 下整体下移 1 格 (+cell_size.y) 使字符格与碰撞箱严格对齐。
	var y_shift := cell_size.y if tree_mode else 0.0
	origin = Vector2(-float(grid_cols) * 0.5 * cell_size.x, -float(lines.size() - 1) * cell_size.y + y_shift)
	queue_redraw()

## 基础层照 GlyphGrid 的画法（单色）；改动过的格子**用各自颜色重画一遍**。
func _draw() -> void:
	super()
	if _tinted.is_empty() or font == null or _shattered or not NearOverlay.tint_enabled:
		return
	for cell in _tinted:
		var s: Array = sample(local_of(int(cell[0]), int(cell[1])))
		var m := Transform2D(float(s[1]), Vector2(float(s[2]), float(s[2])))
		m.origin = s[0]
		draw_set_transform_matrix(m)
		draw_char(font, Vector2.ZERO, String(cell[2]), font_size, cell[3])
	draw_set_transform_matrix(Transform2D.IDENTITY)

# ---------------------------------------------------------------- 配方

## 树窗口：整行整列地向 TreeSource 取样。
func _tree_window() -> Array:
	# 窗口**不在这里算** —— 取 TreeSource.window_for()，施工图和 Scenery 用的是同一张表。
	var w := TreeSource.window_for(tree_map_id, grid_cols, grid_rows)
	var out: Array = []
	for r in range(grid_rows):
		var ty := w.position.y + float(r)
		var line := ""
		for c in range(grid_cols):
			line += TreeSource.char_at(w.position.x + float(c), ty)
		out.append(line)
	return out

func compose() -> Array:
	if tree_mode:
		return _tree_window()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	match recipe:
		Recipe.WHOLE_TREE:
			return _whole_tree(rng)
		Recipe.TRUNK:
			return _trunk(rng)
		Recipe.CANOPY_SPARSE:
			return _canopy(rng, 0.10, symbol_count)
		Recipe.CANOPY_DENSE:
			return _canopy(rng, 0.22, symbol_count)
		Recipe.CANOPY_SYMBOLS:
			return _canopy(rng, 0.05, symbol_count)
		Recipe.BRANCH:
			return _branch(rng)
		Recipe.BRANCH_END:
			return _branch_end(rng)
	return _blank()

func _blank() -> Array:
	var out: Array = []
	for r in range(grid_rows):
		out.append(" ".repeat(grid_cols))
	return out

## 根区：一整棵树 —— 树干从画面顶端垂到地面，基部散开成根。
func _whole_tree(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for row in range(grid_rows):
		var root_row := row - (grid_rows - root_rows)
		var chars := ""
		for col in range(grid_cols):
			var acol := absi(col - grid_cols / 2)
			if root_row < 0:
				if acol <= trunk_half:
					chars += ":" if rng.randf() < 0.12 else "|"
				elif acol <= trunk_half + branch_stubs and rng.randf() < 0.16:
					chars += "-"
				else:
					chars += " "
			else:
				var spread := trunk_half + 1 + root_row * 3
				if acol > spread:
					chars += " "
				elif acol <= trunk_half:
					chars += "|"
				else:
					chars += "/" if col < grid_cols / 2 else "\\"
		out.append(chars)
	return out

## 树干段：两根粗大的树干条带贯穿整屏，**不封口**（往上望不到顶）。
func _trunk(rng: RandomNumberGenerator) -> Array:
	var a0 := int(float(grid_cols) * 0.30)
	var a1 := int(float(grid_cols) * 0.46)
	var b0 := int(float(grid_cols) * 0.62)
	var b1 := int(float(grid_cols) * 0.78)
	var out: Array = []
	for row in range(grid_rows):
		var chars := ""
		for col in range(grid_cols):
			var in_a := col >= 0 and col < a1
			var in_b := col >= b0 and col < grid_cols
			if not (in_a or in_b):
				chars += " "
				continue
			if in_a and col < a0:
				chars += "(" if rng.randf() < 0.25 else " "
			elif in_b and col >= b1:
				chars += ")" if rng.randf() < 0.25 else " "
			elif rng.randf() < 0.08:
				chars += ":"
			elif rng.randf() < 0.18:
				chars += " "
			else:
				chars += "|"
		out.append(chars)
	return out

## 树冠：枝叶团 + 漂浮符号。density 是枝叶密度，symbols 是符号个数。
func _canopy(rng: RandomNumberGenerator, density: float, symbols: int) -> Array:
	var grid := _char_grid()
	for i in range(patches):
		var cx := rng.randi_range(4, grid_cols - 5)
		var cy := rng.randi_range(1, grid_rows - 2)
		var r := rng.randi_range(3, 7)
		for dy in range(-r, r + 1):
			for dx in range(-r * 2, r * 2 + 1):
				var x := cx + dx
				var y := cy + dy
				if x < 0 or x >= grid_cols or y < 0 or y >= grid_rows:
					continue
				if Vector2(float(dx) / 2.0, float(dy)).length() > float(r):
					continue
				if rng.randf() < density:
					grid[y][x] = "." if rng.randf() < 0.7 else "'"
	for i in range(symbols):
		var sx := rng.randi_range(6, grid_cols - 8)
		var sy := rng.randi_range(1, grid_rows - 2)
		var ch: String = SYMBOLS[rng.randi_range(0, SYMBOLS.size() - 1)]
		for j in range(ch.length()):
			var x := sx + j
			if x >= 0 and x < grid_cols:
				grid[sy][x] = ch.substr(j, 1)
	return _to_lines(grid)

## 树枝段：上方一条横枝，下方稀疏且逐渐变淡（「下面很深」）。
func _branch(rng: RandomNumberGenerator) -> Array:
	var grid := _char_grid()
	var branch_row := 1
	for col in range(grid_cols):
		if rng.randf() < 0.85:
			grid[branch_row][col] = "="
	for row in range(branch_row + 2, grid_rows):
		# 越往下越稀 —— 下面很深
		var p := 0.30 * (1.0 - float(row - branch_row) / float(grid_rows - branch_row))
		for col in range(grid_cols):
			if rng.randf() < p:
				grid[row][col] = "."
	return _to_lines(grid)

## 侧枝房间：四面包裹的枝叶（枝的尽头，被叶子围住）。
func _branch_end(rng: RandomNumberGenerator) -> Array:
	var grid := _char_grid()
	for row in range(grid_rows):
		for col in range(grid_cols):
			var edge := minf(minf(float(col), float(grid_cols - 1 - col)), minf(float(row), float(grid_rows - 1 - row)))
			var p := clampf(0.55 - edge * 0.05, 0.0, 0.55)
			if rng.randf() < p:
				grid[row][col] = "." if rng.randf() < 0.8 else "'"
	return _to_lines(grid)

# ---------------------------------------------------------------- 小工具

func _char_grid() -> Array:
	var g: Array = []
	for r in range(grid_rows):
		var line: Array = []
		for c in range(grid_cols):
			line.append(" ")
		g.append(line)
	return g

func _to_lines(grid: Array) -> Array:
	var out: Array = []
	for line in grid:
		out.append("".join(line))
	return out
