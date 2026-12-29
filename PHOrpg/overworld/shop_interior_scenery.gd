class_name ShopInteriorScenery
extends Node2D
## 培训机构门店 Top-Down「纯字符画」室内布景（严格 12×18 字符格，零矢量矩形/圆圈家具）。
## 方案 A：100% 字符画载体 + 明亮白炽灯/试卷纸白配色反差（单屏 80×32 格 = 960×576 居中于 1280×720）。

const CELL_W := 12.0
const CELL_H := 18.0
const COLS := 80
const ROWS := 32
const ORIGIN := Vector2(160.0, 72.0)

## 角色调色板代码（单字符网格着色）
const PAL := {
	".": Color("#cfd5c2"), # 浅纸白地板瓷砖点
	"w": Color("#4a5360"), # 建筑实心墙框
	"l": Color("#1cb8a8"), # 冷白荧光灯管
	"r": Color("#c42525"), # 机构大红横幅
	"y": Color("#b87a00"), # 亮金/醒目招牌字
	"b": Color("#1b58a8"), # 机构喜报蓝
	"o": Color("#c85a12"), # 机构橙海报
	"k": Color("#2a313c"), # 深墨黑正文/店员
	"d": Color("#7a511e"), # 木色前台柜台
	"g": Color("#1f7d42"), # 盆栽绿/收银绿
	"c": Color("#158a82"), # 玻璃门青
	"s": Color("#7c8578"), # 浅灰装饰/椅子
}

var _grid: Array = []   # Array[Array[Dictionary{ch, col}]]
var _time: float = 0.0

func _ready() -> void:
	_build_grid()
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _build_grid() -> void:
	_grid.clear()
	# 1. 铺满试卷纸白瓷砖字符地板（每 4×2 格一个微 +）
	for r in range(ROWS):
		var row: Array = []
		for c in range(COLS):
			var ch := " "
			if r >= 6 and r < ROWS - 1 and c > 0 and c < COLS - 1:
				if c % 4 == 0 and r % 2 == 0:
					ch = "+"
				elif c % 4 == 2 and r % 2 == 1:
					ch = "·"
			row.append({"ch": ch, "col": "."})
		_grid.append(row)

	# 2. 外围双线字符墙体
	_put_box(0, 0, COLS, ROWS, "w", true)
	# 后墙分隔线（第 6 行）
	_put_text(1, 6, "═".repeat(COLS - 2), "w")
	_set_cell(0, 6, "╠", "w")
	_set_cell(COLS - 1, 6, "╣", "w")

	# 3. 顶部三条荧光灯管（纯字符块 ▀█）
	for lx in [10, 34, 58]:
		_put_text(lx, 1, "╞══════════╡", "l")

	# 4. 后墙三大培训机构字符海报/横幅
	# 左海报：喜报（col 3..21, row 2..5）
	_put_box(3, 2, 19, 4, "b", false)
	_put_text(5, 3, "【 喜 报 】", "b")
	_put_text(4, 4, "理解率 99.9%", "k")

	# 中主横幅：圆辅导（col 23..56, row 2..5）
	_put_box(23, 2, 34, 4, "r", true)
	_put_text(25, 3, "▓▓ ★ 圆 辅 导 · 保 过 班 ★ ▓▓", "r")
	_put_text(25, 4, "╭(o_o)╯ 爬树也要刷完卷 ╰(o_o)╮", "y")

	# 右海报：机构卷（col 58..76, row 2..5）
	_put_box(58, 2, 19, 4, "o", false)
	_put_text(60, 3, "【 机构卷 】", "o")
	_put_text(59, 4, "仅售碎片·无函数", "k")

	# 5. 柜台后的辅导老师（纯字符形象 + 台词）
	_put_text(37, 7, "╭───╮", "k")
	_put_text(37, 8, "│•_•│", "k")
	_put_text(44, 7, "「同学，办卡吗？」", "r")

	# 6. 前台柜台（col 24..55, row 9..12，严格对齐 CounterCollider）
	_put_box(24, 9, 32, 4, "d", true)
	_put_text(25, 10, "░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░", "d")
	_put_text(26, 11, "≡押题  ▓▓ 购买台 ▓▓  [￥收银]", "k")

	# 7. 左侧候考长椅 & 五年高数教辅堆（col 2..12, row 12..21，对齐 LeftZoneCollider）
	_put_box(2, 12, 11, 10, "s", false)
	_put_text(4, 13, "[∏] [∏]", "b")
	_put_text(4, 14, "候考椅", "s")
	_put_text(3, 16, "═════════", "r")
	_put_text(3, 17, "≡≡≡≡≡≡≡≡≡", "r")
	_put_text(4, 18, "五年高数", "k")
	_put_text(4, 19, "三年模拟", "k")
	_put_text(3, 20, "═════════", "r")

	# 8. 右侧简章架 & 字符盆栽（col 67..77, row 12..21，对齐 RightZoneCollider）
	_put_box(67, 12, 11, 10, "s", false)
	_put_text(69, 13, "简章架", "b")
	_put_text(68, 14, "├─冲刺班", "k")
	_put_text(68, 15, "├─押题班", "k")
	_put_text(68, 16, "└─保过班", "k")
	_put_text(70, 18, "♣ ♣ ♣", "g")
	_put_text(70, 19, "\\███/", "d")
	_put_text(70, 20, " ▀▀▀ ", "d")

	# 9. 底部玻璃出口门（col 32..47, row 30..31，对齐 ExitDoor Portal）
	_put_text(31, 30, "╠══░░░░░░░░░░░░══╣", "c")
	_put_text(31, 31, "╩═ ▼ 推门离开 ▼ ═╩", "c")

func _set_cell(c: int, r: int, ch: String, col_key: String) -> void:
	if r < 0 or r >= ROWS or c < 0 or c >= COLS:
		return
	_grid[r][c] = {"ch": ch, "col": col_key}

func _put_box(x: int, y: int, w: int, h: int, col_key: String, dbl: bool) -> void:
	var tl := "╔" if dbl else "┌"
	var tr := "╗" if dbl else "┐"
	var bl := "╚" if dbl else "└"
	var br := "╝" if dbl else "┘"
	var hz := "═" if dbl else "─"
	var vt := "║" if dbl else "│"
	for c in range(x, x + w):
		_set_cell(c, y, hz, col_key)
		_set_cell(c, y + h - 1, hz, col_key)
	for r in range(y, y + h):
		_set_cell(x, r, vt, col_key)
		_set_cell(x + w - 1, r, vt, col_key)
	_set_cell(x, y, tl, col_key)
	_set_cell(x + w - 1, y, tr, col_key)
	_set_cell(x, y + h - 1, bl, col_key)
	_set_cell(x + w - 1, y + h - 1, br, col_key)

func _put_text(x: int, y: int, text: String, col_key: String) -> void:
	var col := x
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		var is_wide := ch.unicode_at(0) > 0x2E80
		_set_cell(col, y, ch, col_key)
		if is_wide:
			# 宽字符占两列，清空下一格防止重影
			_set_cell(col + 1, y, "", col_key)
			col += 2
		else:
			col += 1

func _draw() -> void:
	var f := NpcVisual._font()
	var blink := fmod(_time, 3.6) > 3.45
	var pulse := 0.5 + 0.5 * sin(_time * 2.4)

	# 室外暗幕 + 室内明亮试卷纸白底纸（仅此两块底色，室内一切结构 100% 由字符格构成）
	draw_rect(Rect2(-800.0, -500.0, 2880.0, 1720.0), Color("#10141d"), true)
	draw_rect(Rect2(ORIGIN, Vector2(float(COLS) * CELL_W, float(ROWS) * CELL_H)), Color("#f3f4ec"), true)

	for r in range(ROWS):
		var row: Array = _grid[r]
		var py := ORIGIN.y + float(r + 1) * CELL_H - 3.0
		for c in range(COLS):
			var cell: Dictionary = row[c]
			var ch: String = String(cell["ch"])
			if ch == "" or ch == " ":
				continue
			# 辅导老师眨眼动画（纯字符替换 • -> -）
			if r == 8 and (c == 38 or c == 40) and blink:
				ch = "-"
			var ck: String = String(cell["col"])
			var col: Color = PAL.get(ck, PAL["k"])
			if ck == "l":
				col = col.lerp(Color("#7cf7ea"), 0.35 * pulse)
			var px := ORIGIN.x + float(c) * CELL_W
			draw_string(f, Vector2(px, py), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
