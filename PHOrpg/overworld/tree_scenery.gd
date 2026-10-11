class_name TreeScenery
extends GlyphGrid
## 第0关的树 —— 字符画布景。**先让它有东西站得住，美术后面优化。**
##
## 组成：树干（|） + 侧枝残桩（-） + 树根（/ \ _） + 地面（_）。
## 只用基础 ASCII，避免字体缺字变成豆腐块。
##
## 「树消失」按 §2.9 是**跨图一致的全局事实**：记进 Progress 计数器，
## 每张区域图加载时自检，所以双向走动不会出现「上层没了、下层还在」。

const GONE_COUNTER := "lv0_tree_gone"

@export var height_rows: int = 22
@export var trunk_half: int = 3
@export var root_rows: int = 5
@export var branch_stubs: int = 7
@export var ground_width: int = 110
@export var seed_value: int = 20261010

func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	if is_gone():
		visible = false
		return
	rebuild()

static func is_gone() -> bool:
	return Progress.count(GONE_COUNTER) > 0

func rebuild() -> void:
	var lines := compose()
	set_text(lines)
	# 水平居中，底行落在节点原点
	origin = Vector2(-float(ground_width + 1) * 0.5 * cell_size.x, -float(lines.size() - 1) * cell_size.y)

func compose() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var total_rows := height_rows + root_rows + 1
	var half_span := int(ground_width * 0.5)
	var out: Array = []
	for row in range(total_rows):
		var is_ground := row == total_rows - 1
		var root_row := row - height_rows
		var chars := ""
		for col in range(-half_span, half_span + 1):
			chars += _cell(root_row, col, is_ground, rng)
		out.append(chars)
	return out

func _cell(root_row: int, col: int, is_ground: bool, rng: RandomNumberGenerator) -> String:
	if is_ground:
		return "_"
	var acol := absi(col)
	if root_row < 0:
		if acol <= trunk_half:
			return ":" if rng.randf() < 0.12 else "|"
		if acol <= trunk_half + branch_stubs and rng.randf() < 0.16:
			return "-"
		return " "
	var spread := trunk_half + 1 + root_row * 4
	if acol > spread:
		return " "
	if acol <= trunk_half:
		return "|"
	if root_row == root_rows - 1 and acol >= spread - 1:
		return "_"
	return "/" if col < 0 else "\\"

## 让树消失：有 GlyphField 就碎给它，没有就直接隐藏。幂等。
func vanish(field: GlyphField = null) -> int:
	var made := 0
	if not is_gone():
		Progress.bump(GONE_COUNTER)
	if field != null:
		if field.font == null:
			field.font = font
		field.global_position = Vector2.ZERO
		made = shatter(field, GlyphSeeders.Scatter.new(260.0, 0.8, 700.0), {
			"origin": global_position + Vector2(0.0, -float(height_rows) * cell_size.y * 0.5),
		})
	else:
		visible = false
	return made
