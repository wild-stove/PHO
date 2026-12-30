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
const FLOAT_SYMBOLS_LOW := ["∫", "∂", "Σ", "x", "d", "+"]
const FLOAT_SYMBOLS_MID := ["∫", "∂", "Σ", "∇", "ε", "δ", "i", "∞", "λ"]
const FLOAT_SYMBOLS_HIGH := ["∫", "∂", "∮", "∇", "Σ", "i", "ω", "π", "∞", "λ", "ε", "δ"]

## 按高度递进的空中漂浮符号配置：{count, tier(0/1/2), alpha_min, alpha_max, size_min, size_max}
const FLOAT_PRESETS := {
	"lv0_root":           {"count": 6,  "tier": 0, "a0": 0.18, "a1": 0.28, "s0": 14, "s1": 18},
	"lv0_trunk_low":      {"count": 16, "tier": 0, "a0": 0.22, "a1": 0.34, "s0": 14, "s1": 20},
	"lv0_twig_matrix":    {"count": 16, "tier": 0, "a0": 0.22, "a1": 0.34, "s0": 14, "s1": 20},
	"lv0_branch_matrix":  {"count": 14, "tier": 0, "a0": 0.22, "a1": 0.34, "s0": 14, "s1": 20},
	"lv0_lower":          {"count": 28, "tier": 1, "a0": 0.26, "a1": 0.42, "s0": 15, "s1": 22},
	"lv0_twig_grad":      {"count": 24, "tier": 1, "a0": 0.26, "a1": 0.42, "s0": 15, "s1": 22},
	"lv0_branch_grad":    {"count": 20, "tier": 1, "a0": 0.26, "a1": 0.42, "s0": 15, "s1": 22},
	"lv0_trunk_mid":      {"count": 38, "tier": 1, "a0": 0.30, "a1": 0.48, "s0": 16, "s1": 24},
	"lv0_twig_epsdelta":  {"count": 32, "tier": 1, "a0": 0.30, "a1": 0.48, "s0": 16, "s1": 24},
	"lv0_branch_epsdelta":{"count": 26, "tier": 1, "a0": 0.30, "a1": 0.48, "s0": 16, "s1": 24},
	"lv0_mid":            {"count": 56, "tier": 2, "a0": 0.34, "a1": 0.54, "s0": 16, "s1": 26},
	"lv0_trunk_high":     {"count": 58, "tier": 2, "a0": 0.36, "a1": 0.56, "s0": 16, "s1": 28},
	"lv0_twig_contour":   {"count": 46, "tier": 2, "a0": 0.36, "a1": 0.56, "s0": 16, "s1": 28},
	"lv0_branch_contour": {"count": 36, "tier": 2, "a0": 0.36, "a1": 0.56, "s0": 16, "s1": 28},
	"lv0_upper":          {"count": 76, "tier": 2, "a0": 0.40, "a1": 0.64, "s0": 18, "s1": 30},
}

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
	z_index = -10
	if font == null:
		font = ThemeDB.fallback_font
	if tree_mode and color == Color.WHITE:
		# 近景底层树体字符保持柔和深靛蓝（不抢前景平台、小生物与主角的风头，同时保留纸面字符质感）
		color = Color(0.28, 0.36, 0.58, 0.52)
	# 正常通关后树体保持可见，方便玩家自由返回探索
	rebuild()

static func is_gone() -> bool:
	return Progress.count(GONE_COUNTER) > 0

## 近景编辑器加的格子（带颜色），由 _draw 覆盖画一遍 —— 游戏里因此能看出哪些是加的。
var _tinted: Array = []
## 前景全字符无缝「背景同色遮罩」（复用 SkyBackdrop 精确 SCREEN_UV 渐变，完全隐形融入夜空并彻底阻断远景穿透）
var _backing_rects: Array[Rect2] = []
## 近景树体大结构平滑剪影与外轮廓柔光边（替代高频密集背景字符，彻底消除闪烁并凸显前景平台与角色）
var _silhouette_rects: Array[Rect2] = []
var _rim_rects: Array[Rect2] = []
var _mask_node: Node2D = null
## 空中漂浮数学符号（只在树体之外的空旷天空中缓慢呼吸飘动，从根区到高层密度与抽象度递增）
var _floaters: Array = []
var _float_t: float = 0.0
static var _warned_missing: Dictionary = {}
static var _sky_mask_mat: ShaderMaterial = null

const SKY_MASK_SHADER := """
shader_type canvas_item;
uniform vec4 col_top : source_color = vec4(0.035, 0.031, 0.086, 1.0);
uniform vec4 col_mid : source_color = vec4(0.071, 0.082, 0.188, 1.0);
uniform vec4 col_bot : source_color = vec4(0.114, 0.137, 0.259, 1.0);
uniform vec4 col_glow : source_color = vec4(0.165, 0.145, 0.305, 1.0);
void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 g = mix(col_top.rgb, col_mid.rgb, smoothstep(0.0, 0.55, uv.y));
	g = mix(g, col_bot.rgb, smoothstep(0.45, 1.0, uv.y));
	vec2 d = (uv - vec2(0.5, 0.62)) * vec2(1.15, 1.35);
	float glow = exp(-dot(d, d) * 2.4) * 0.42;
	g = mix(g, col_glow.rgb, glow);
	vec2 v = (uv - vec2(0.5)) * 1.45;
	float vig = clamp(1.0 - dot(v, v) * 0.22, 0.68, 1.0);
	COLOR = vec4(g * vig, 1.0);
}
"""

static func _get_sky_mask_mat() -> ShaderMaterial:
	if _sky_mask_mat == null:
		var sh := Shader.new()
		sh.code = SKY_MASK_SHADER
		_sky_mask_mat = ShaderMaterial.new()
		_sky_mask_mat.shader = sh
	return _sky_mask_mat

func _ensure_mask_node() -> void:
	if _mask_node != null and is_instance_valid(_mask_node):
		return
	_mask_node = Node2D.new()
	_mask_node.name = "SkyMask"
	_mask_node.show_behind_parent = true
	_mask_node.material = _get_sky_mask_mat()
	_mask_node.draw.connect(_draw_sky_mask)
	add_child(_mask_node)

func _draw_sky_mask() -> void:
	if _shattered or _backing_rects.is_empty():
		return
	for r in _backing_rects:
		_mask_node.draw_rect(r, Color.WHITE, true)

func _process(delta: float) -> void:
	if not visible or _floaters.is_empty():
		return
	_float_t += delta
	queue_redraw()

func rebuild() -> void:
	var lines := compose()
	_tinted = []
	_floaters.clear()
	if tree_mode:
		# 近景编辑器导出的改动（样式块 + 单格）叠在树窗口字符之上
		var ov := NearOverlay.for_map(tree_map_id)
		var miss := ov.missing_styles()
		if not miss.is_empty() and not _warned_missing.has(tree_map_id):
			_warned_missing[tree_map_id] = true
			push_warning("近景：地图 %s 引用了找不到定义的样式 %s —— 这些改动不会显示（请在近景编辑器里点一次「保存全部」或「下载样式 JSON」再导入）" % [tree_map_id, str(miss)])
		_tinted = ov.apply(lines)
	# 若启用了分色前景，将已被 _tinted 覆盖的坐标从基础单色层挖空，避免同一格先画单色底再叠画彩色字符造成重影
	var base_lines := lines.duplicate()
	if tree_mode and not _tinted.is_empty() and NearOverlay.tint_enabled:
		var row_chars: Array = []
		for l in base_lines:
			row_chars.append(NearOverlay.chars_of(String(l)))
		for cell in _tinted:
			var cx := int(cell[0])
			var cy := int(cell[1])
			if cy >= 0 and cy < row_chars.size():
				var rc: Array = row_chars[cy]
				if cx >= 0 and cx < rc.size():
					rc[cx] = " "
		for ri in range(row_chars.size()):
			base_lines[ri] = "".join(row_chars[ri])
	set_text(base_lines)
	# Godot 的 draw_char 以文字基线 (baseline) 为 y=0 向上绘制，导致树窗口整体相对工程碰撞箱偏高 1 个字符格；
	# tree_mode 下整体下移 1 格 (+cell_size.y) 使字符格与碰撞箱严格对齐。
	var y_shift := cell_size.y if tree_mode else 0.0
	origin = Vector2(-float(grid_cols) * 0.5 * cell_size.x, -float(lines.size() - 1) * cell_size.y + y_shift)
	_backing_rects.clear()
	if tree_mode:
		_ensure_mask_node()
		_build_backing(lines)
		_build_floaters(lines)
		if _mask_node != null:
			_mask_node.queue_redraw()
	queue_redraw()

## 按行合并所有非空前景字符格为无缝不透明遮罩（不留任何行间/格间缝隙，彻底阻断远景穿透与频闪），
## 同时为未着色的底层树体大结构构建平滑剪影与柔和外轮廓边。
func _build_backing(lines: Array) -> void:
	_silhouette_rects.clear()
	_rim_rects.clear()
	var cw := cell_size.x
	var ch := cell_size.y
	# draw_char 以文字基线 y=0 向上绘制，实际字形占据 [-ch + 3, +3] 区间
	var y_top_off := -ch + 3.0
	var tinted_map: Dictionary = {}
	for cell in _tinted:
		tinted_map[Vector2i(int(cell[0]), int(cell[1]))] = true
	var rows_n := lines.size()
	for r in range(rows_n):
		var line: String = String(lines[r])
		var prev_line: String = String(lines[r - 1]) if r > 0 else ""
		var n := line.length()
		var c := 0
		while c < n:
			if line.substr(c, 1) == " ":
				c += 1
				continue
			var c0 := c
			while c < n and line.substr(c, 1) != " ":
				c += 1
			var p0 := local_of(c0, r)
			var rect := Rect2(p0.x, p0.y + y_top_off, float(c - c0) * cw + 0.5, ch + 0.6)
			_backing_rects.append(rect)
		# 单独合并未着色的纯树体大结构区域为平滑剪影
		c = 0
		while c < n:
			if line.substr(c, 1) == " " or tinted_map.has(Vector2i(c, r)):
				c += 1
				continue
			var s0 := c
			while c < n and line.substr(c, 1) != " " and not tinted_map.has(Vector2i(c, r)):
				c += 1
			var sp0 := local_of(s0, r)
			var sw := float(c - s0) * cw + 0.5
			_silhouette_rects.append(Rect2(sp0.x, sp0.y + y_top_off, sw, ch + 0.6))
			# 左右/顶部邻接天空处加 2px 微光轮廓
			if s0 == 0 or line.substr(s0 - 1, 1) == " ":
				_rim_rects.append(Rect2(sp0.x, sp0.y + y_top_off, 2.0, ch + 0.6))
			if c >= n or line.substr(c, 1) == " ":
				_rim_rects.append(Rect2(sp0.x + sw - 2.0, sp0.y + y_top_off, 2.0, ch + 0.6))
			if r == 0 or (s0 < prev_line.length() and prev_line.substr(s0, 1) == " "):
				_rim_rects.append(Rect2(sp0.x, sp0.y + y_top_off, sw, 2.0))

## 在空旷天空/树冠间隙中生成确定性空中漂浮符号（不压实心树干或平台）
func _build_floaters(lines: Array) -> void:
	var cfg: Dictionary = FLOAT_PRESETS.get(tree_map_id, {})
	if cfg.is_empty() or lines.is_empty():
		return
	var target_n: int = int(cfg["count"])
	var tier: int = int(cfg["tier"])
	var pool: Array = FLOAT_SYMBOLS_LOW if tier == 0 else (FLOAT_SYMBOLS_MID if tier == 1 else FLOAT_SYMBOLS_HIGH)
	var palette := [
		Color("#5ef2e6"), # 青碧
		Color("#8fa8ff"), # 淡长春花蓝
		Color("#ffcb57"), # 暖金
		Color("#d484a6"), # 淡玫红
		Color("#e8dfc8"), # 象牙白
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ tree_map_id.hash()
	var rows_n := lines.size()
	var attempts := target_n * 14
	for _a in range(attempts):
		if _floaters.size() >= target_n:
			break
		var r := rng.randi_range(2, maxi(rows_n - 3, 2))
		var line: String = String(lines[r])
		if line.length() < 8:
			continue
		var c := rng.randi_range(3, line.length() - 4)
		# 优先在空旷天空生成；树冠密集层 (tier >= 1) 若空地少也允许浮在稀疏叶隙上，不压实心树干与平台
		var ch_mid := line.substr(c, 1)
		var ch_l := line.substr(c - 1, 1)
		var ch_r := line.substr(c + 1, 1)
		var is_open := (ch_mid == " " and ch_l == " " and ch_r == " ")
		var is_sparse_leaf := (tier >= 1 and _a > attempts / 2 and " .',:".contains(ch_mid))
		if not (is_open or is_sparse_leaf):
			continue
		var pos := local_of(c, r)
		var too_close := false
		for existing in _floaters:
			if (existing["pos"] as Vector2).distance_squared_to(pos) < 3600.0:
				too_close = true
				break
		if too_close:
			continue
		var col: Color = palette[rng.randi_range(0, palette.size() - 1)]
		_floaters.append({
			"pos": pos,
			"ch": String(pool[rng.randi_range(0, pool.size() - 1)]),
			"size": rng.randi_range(int(cfg["s0"]), int(cfg["s1"])),
			"col": col,
			"a": rng.randf_range(float(cfg["a0"]), float(cfg["a1"])),
			"phase": rng.randf_range(0.0, TAU),
			"ax": rng.randf_range(4.0, 11.0),
			"ay": rng.randf_range(6.0, 15.0),
			"spd": rng.randf_range(0.55, 1.15),
		})

## 基础层：SkyMask 在背后铺夜空同色遮罩 -> 本节点画柔和近景底纹 + 高亮着色前景 + 空中漂浮符号。
func _draw() -> void:
	super()
	if not _tinted.is_empty() and font != null and not _shattered and NearOverlay.tint_enabled:
		for cell in _tinted:
			var s: Array = sample(local_of(int(cell[0]), int(cell[1])))
			var m := Transform2D(float(s[1]), Vector2(float(s[2]), float(s[2])))
			m.origin = s[0]
			draw_set_transform_matrix(m)
			draw_char(font, Vector2.ZERO, String(cell[2]), font_size, cell[3])
		draw_set_transform_matrix(Transform2D.IDENTITY)

	if not _floaters.is_empty() and not _shattered:
		var f := NpcVisual._font()
		for fl in _floaters:
			var ph: float = float(fl["phase"])
			var sp: float = float(fl["spd"])
			var p: Vector2 = (fl["pos"] as Vector2) + Vector2(
				cos(_float_t * sp * 0.72 + ph) * float(fl["ax"]),
				sin(_float_t * sp + ph) * float(fl["ay"])
			)
			var base_c: Color = fl["col"]
			var al: float = float(fl["a"]) * (0.72 + 0.28 * sin(_float_t * 1.45 + ph))
			draw_string(f, p, String(fl["ch"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fl["size"]),
				Color(base_c.r, base_c.g, base_c.b, al))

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
