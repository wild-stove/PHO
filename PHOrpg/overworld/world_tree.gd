class_name WorldTree
extends GlyphGrid
## 远景：**整棵树**。一个对象，跨图不销毁。
##
## 三条设计约束（见 ⟨PHO/地图设计_第0关.md⟩ 六点五）：
##   1. **窗口式** —— 只生成可见那一段；位置变化时换的是「画哪一段」。
##      整棵树 36000px 一次生成是几万到几十万字符，跑不动；
##      两屏窗口只要 15k 字符，而且只在位置离开窗口中段时才重建（一次滑动约 7 次）。
##   2. **字小显远** —— 字符格 8×12、字号 10（近景是 12×18 / 16）。
##   3. **树大显大** —— 跨度 36000px，1:1，不缩小。
##
## 世界树上留了六处「跳过的距离」—— 那是没玩到的树，但切图时远景会滑过去，
## 所以玩家看得见它掠过去。这就是「有部分距离被跳过」。

const TREE_H := 36000.0
const TREE_HALF_W := 500.0
const CELL := Vector2(8.0, 12.0)
const FONT_SIZE := 10
## 窗口高两屏。只画一屏的话，滑动时每一行都要重建，太频。
const WINDOW_ROWS := 120
## 滑动速度（px/s）。3500~5000px 的段间距离约 0.5s 走完。
const SLIDE_SPEED := 9000.0
## 地图内移动时的视差系数：玩家在**图内**每移动 1px，远景只滚 0.35px。
## 不滚动就等于贴在地图上（不像远景）；1:1 滚动又等于和地图同深。
const PARALLAX := 0.35
## 小侧枝：**每 SMALL_EVERY 行一条**（按行号取模，和窗口位置无关）。
## 之前用固定高度列表，结果每约 2000px 才一条，而窗口只有 1440px —— 整窗一条都没有。
const SMALL_EVERY := 16
## 大侧枝：**恰好长在四张树枝段接出去的高度上**，让玩家在远景上看得见"这里有一条侧路"。
## 高度 = 宿主图区间起点 + 该图 Branch 门的 y。
const BIG_BRANCHES := [26800.0, 22080.0, 11900.0, 6460.0]
## 大侧枝朝哪边伸（和那扇 Branch 门在图里的左右一致）。
const BIG_SIDE := [-1.0, 1.0, -1.0, 1.0]

## 可玩区间（世界树上的 y0..y1）。图上叫 [PLAY]；区间之间就是「跳过的距离」。
const BANDS := {
	"lv0_upper": Vector2(1000, 2440),
	"lv0_trunk_high": Vector2(5440, 7600),
	"lv0_mid": Vector2(10600, 13120),
	"lv0_trunk_mid": Vector2(16120, 17920),
	"lv0_lower": Vector2(20920, 23080),
	"lv0_trunk_low": Vector2(26080, 27520),
	"lv0_root": Vector2(30520, 31240),
}

var shown_y: float = TREE_H * 0.5
var target_y: float = TREE_H * 0.5
var _window_y0: float = 0.0
var _map_id: String = ""

func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	cell_size = CELL
	font_size = FONT_SIZE
	z_index = -100
	# 列 0 要对准树的左缘，否则整棵树会从屏幕中心往右铺
	origin = Vector2(-TREE_HALF_W, 0.0)
	# **压暗**：远景是「远处」，不能和地图抢注意力 —— 这是设计里「靠明暗做远近」的落地。
	color = Color(0.45, 0.52, 0.45, 0.35)
	window_for(shown_y)

## 把窗口重定位到以 center_y 为中心。
func window_for(center_y: float) -> void:
	_window_y0 = clampf(center_y - float(WINDOW_ROWS) * 0.5 * CELL.y, 0.0,
		maxf(TREE_H - float(WINDOW_ROWS) * CELL.y, 0.0))
	var lines: Array = []
	for row in range(WINDOW_ROWS):
		lines.append(content_row(_window_y0 + float(row) * CELL.y))
	set_text(lines)
	_place()

## 切到某张图的高度。instant = 不走滑动（初次进入用）。
func set_anchor(tree_y: float, instant: bool = false) -> void:
	target_y = clampf(tree_y, 0.0, TREE_H)
	if instant:
		shown_y = target_y
		window_for(shown_y)

## 世界树上的某个高度，该行画什么。
func content_row(y: float) -> String:
	var half := 0.0
	var canopy := y < 1000.0
	if canopy:
		half = 380.0
	elif y < 28000.0:
		half = lerpf(60.0, 300.0, (y - 1000.0) / 27000.0)
	else:
		half = lerpf(300.0, 620.0, clampf((y - 28000.0) / 8000.0, 0.0, 1.0))
	var cols := int(TREE_HALF_W * 2.0 / CELL.x)
	var out := ""
	for c in range(cols):
		var x := -TREE_HALF_W + float(c) * CELL.x
		var ch := " "
		if absf(x) <= half:
			if canopy:
				ch = "~" if _hash01(x, y) < 0.5 else " "
			elif y >= 28000.0:
				ch = "|" if absf(x) <= half * 0.55 else ("\\" if x < 0.0 else "/")
			elif _hash01(x, y) < 0.07:
				ch = ":"
			elif _hash01(x + 3.0, y) < 0.22:
				ch = " "          # 打散：实心墙会盖住地图
			else:
				ch = "|"
		# 侧枝：远看要有树形，光杆不像树。注意这段在 if 外面 ——
		# 树干旁边（|x| > half）才是长枝的地方。
		if not canopy and absf(x) > half:
			var big := -1
			for i in range(BIG_BRANCHES.size()):
				if absf(y - BIG_BRANCHES[i]) < 40.0:
					big = i
			var row_i := int(round(y / CELL.y))
			var small := (row_i % SMALL_EVERY) == 0
			if big >= 0 or small:
				# 大侧枝伸得远得多，而且只朝它那一边
				var reach: float = half + (420.0 if big >= 0 else 110.0)
				var side_ok: bool = big < 0 or signf(x) == BIG_SIDE[big]
				if side_ok and absf(x) <= reach:
					var t := (absf(x) - half) / maxf(reach - half, 1.0)
					if _hash01(x, y + 7.0) > t * 0.85:
						ch = "/" if x < 0.0 else "\\"
		out += ch
	return out

func _hash01(x: float, y: float) -> float:
	var n := int(x * 0.125) * 73856093 ^ int(y * 0.0833) * 19349663
	return float(absi(n) % 1000) / 1000.0

func _place() -> void:
	var vp := get_viewport_rect().size
	# 屏幕竖向中心 = shown_y + 图内视差偏移；横向把树居中
	position = Vector2(vp.x * 0.5, vp.y * 0.5 + (_window_y0 - shown_y) + _local_scroll())

## 玩家在**当前地图内**的纵向位移带来的滚动。
## 往上爬 -> 树在屏幕上往下走（和切图滑动同一个方向）。
func _local_scroll() -> float:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return 0.0
	var mm := get_tree().get_first_node_in_group("map_manager")
	var mid := 0.0
	if mm != null and mm.current_map != null:
		mid = mm.current_map.global_position.y
	# 玩家在本图里的相对高度（向上为负）
	return -((p.global_position.y - mid) * PARALLAX)

func _process(delta: float) -> void:
	# 跟着当前地图走
	var mm := get_tree().get_first_node_in_group("map_manager")
	if mm != null and String(mm.current_map_id) != _map_id:
		_map_id = String(mm.current_map_id)
		if BANDS.has(_map_id):
			var b: Vector2 = BANDS[_map_id]
			set_anchor((b.x + b.y) * 0.5)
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
