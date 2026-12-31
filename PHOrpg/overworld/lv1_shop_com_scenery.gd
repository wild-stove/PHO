class_name Lv1ShopComScenery
extends Node2D
## 第 1 关「质心」商店 Top-Down 3/4 纯字符画室内布景（严格 12×18 字符格，与第 0 关「圆辅导」工艺一脉相承）。
## 布局严格对齐 lv1_shop_com.tscn 碰撞体与调查点（66×30 格 = 792×540，居中于 960×720，唯一南门防串线）。

const CELL_W := 12.0
const CELL_H := 18.0
const COLS := 66
const ROWS := 30
const ORIGIN := Vector2(84.0, 90.0)

const PAL := {
	".": Color("#c8c5b4"), # 试卷纸白地板瓷砖微点
	"w": Color("#4a473f"), # 教室实心墙框
	"l": Color("#199e98"), # 冷白荧光灯管
	"b": Color("#1e4638"), # 深绿黑板底框与粉笔框
	"c": Color("#f5f7f0"), # 粉笔白字（画在黑板绿底上）
	"y": Color("#b87a00"), # 暖金/提示重点
	"k": Color("#262b34"), # 深墨黑正文/店员
	"d": Color("#7c4f24"), # 木色柜台与书架
	"m": Color("#a87544"), # 浅木纹 ░
	"u": Color("#24528a"), # 程稼夫蓝书脊
	"g": Color("#1e6e48"), # 舒幼生绿书脊 / 盆栽绿
	"r": Color("#b83030"), # 纸带红点/印章红
	"p": Color("#168b86"), # 唯一南门青玻璃
	"s": Color("#767d72"), # 浅灰候考桌椅
}

var _grid: Array = []
var _time: float = 0.0
var _room_cam: Camera2D = null

func _ready() -> void:
	z_index = -5
	_build_grid()
	_room_cam = Camera2D.new()
	_room_cam.name = "RoomCamera"
	_room_cam.position = Vector2(480.0, 360.0)
	add_child(_room_cam)
	_room_cam.make_current()
	queue_redraw()

func _exit_tree() -> void:
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group("player")
	if p != null:
		var pcam := p.get_node_or_null("Camera") as Camera2D
		if pcam != null:
			pcam.make_current()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _build_grid() -> void:
	_grid.clear()
	# 1. 铺满试卷纸白瓷砖字符地板（3/4 俯视：第 0~5 行为北墙立面，第 6~28 行为可行走地板）
	for r in range(ROWS):
		var row: Array = []
		for c in range(COLS):
			var ch := " "
			if r >= 7 and r < ROWS - 1 and c > 0 and c < COLS - 1:
				if c % 4 == 0 and r % 2 == 0:
					ch = "+"
				elif c % 4 == 2 and r % 2 == 1:
					ch = "·"
			row.append({"ch": ch, "col": "."})
		_grid.append(row)

	# 2. 3/4 外围双线字符墙体 + 第 6 行北墙墙脚线（带阴影分隔）
	_put_box(0, 0, COLS, ROWS, "w", true)
	_put_text(1, 6, "═".repeat(COLS - 2), "w")
	_set_cell(0, 6, "╠", "w")
	_set_cell(COLS - 1, 6, "╣", "w")
	_put_text(1, 7, "░".repeat(COLS - 2), ".")

	# 3. 顶部两条日光灯管
	for lx in [6, 48]:
		_put_text(lx, 1, "╞══════════╡", "l")

	# 4. 北墙中央大黑板（col 14..51, row 1..5，3/4 正面立面）
	_put_box(14, 1, 38, 5, "d", true)
	_put_text(16, 2, "★ 质 心  r_c = Σ(m_i·r_i)/Σm_i", "c")
	_put_text(16, 3, "ΣF = M·a_c    /|\\   仅售力学碎片", "c")
	_put_text(16, 4, "───────────── /_●\\  函数永不上架", "c")

	# 北墙左右两侧小告示牌
	_put_box(2, 2, 11, 4, "s", false)
	_put_text(3, 3, "【守则】", "y")
	_put_text(3, 4, "先找质心", "k")

	_put_box(53, 2, 11, 4, "s", false)
	_put_text(54, 3, "【价目】", "r")
	_put_text(54, 4, "卷换碎片", "k")

	# 5. 柜台后店员（3/4 站立于柜台之后：col 30..35, row 9..10）
	_put_text(30, 9, "╭───╮", "k")
	_put_text(30, 10, "│•_•│", "k")
	_put_text(36, 9, "「质心·现称碎片」", "y")

	# 6. 3/4 俯视木质柜台（col 19..46, row 11..15，顶面 + 正面木纹立面，对齐 CounterCollider）
	_put_box(19, 11, 28, 5, "d", true)
	_put_text(20, 12, " (◷)停表  ▓▓质心台▓▓  ···", "k")
	_put_text(20, 13, "══════════════════════════", "d")
	_put_text(20, 14, "░░░░░░░░░░░░░░░░░░░░░░░░░░", "m")

	# 7. 左侧实验候考桌与单摆模型（col 2..10, row 12..21）
	_put_box(2, 12, 9, 10, "s", false)
	_put_text(3, 13, "实验桌", "k")
	_put_text(4, 14, "╭─┬─╮", "w")
	_put_text(4, 15, "│ │ │", "w")
	_put_text(4, 16, "│ ● │", "y")
	_put_text(4, 17, "╰───╯", "w")
	_put_text(3, 19, "[∏] [∏]", "s")
	_put_text(3, 20, " 候考椅", "s")

	# 8. 右侧 3/4 木质书架（col 57..64, row 8..24，严格对齐 ShelfCollider 与三本书调查点！）
	_put_box(57, 8, 8, 17, "d", true)
	_put_text(58, 9, "░书架░", "y")
	_put_text(58, 10, "══════", "d")
	_put_text(58, 11, "█程·力", "u")
	_put_text(58, 12, "█力篇", "u")
	_put_text(58, 13, "──────", "d")
	_put_text(58, 15, "█舒·力", "g")
	_put_text(58, 16, "█力学  ", "g")
	_put_text(58, 17, "──────", "d")
	_put_text(58, 19, "▒朗道 ", "k")
	_put_text(58, 20, "(极薄)", "s")
	_put_text(58, 21, "──────", "d")
	_put_text(58, 22, " ♣♣♣ ", "g")
	_put_text(58, 23, " \\██/ ", "d")

	# 9. 唯一南门（纯玻璃推门建筑造型，不写 UI 提示字，与 ExitDoor 判定区分离）
	_put_text(26, 28, "╠══░░░░░░══╣", "p")
	_put_text(26, 29, "╩══▒▒▒▒▒▒══╩", "p")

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
			_set_cell(col + 1, y, "", col_key)
			col += 2
		else:
			col += 1

func _draw() -> void:
	var f := NpcVisual._font()
	var blink := fmod(_time, 3.8) > 3.65

	# 室外暗幕 + 室内明亮试卷纸白底纸 + 北墙微灰底 + 黑板深绿底遮罩（确保白粉笔字清晰！）
	draw_rect(Rect2(-600.0, -400.0, 2200.0, 1520.0), Color("#12151e"), true)
	draw_rect(Rect2(ORIGIN, Vector2(float(COLS) * CELL_W, float(ROWS) * CELL_H)), Color("#f2efe4"), true)
	draw_rect(Rect2(ORIGIN + Vector2(CELL_W, CELL_H), Vector2(float(COLS - 2) * CELL_W, 5.0 * CELL_H)), Color("#e2ddd0"), true)
	draw_rect(Rect2(ORIGIN + Vector2(14.0 * CELL_W, 1.0 * CELL_H), Vector2(38.0 * CELL_W, 5.0 * CELL_H)), Color("#1e3d33"), true)
	# 柜台与书架底部淡影（3/4 落地感）
	draw_rect(Rect2(ORIGIN + Vector2(19.0 * CELL_W + 4.0, 16.0 * CELL_H), Vector2(28.0 * CELL_W, 8.0)), Color(0.0, 0.0, 0.0, 0.14), true)
	draw_rect(Rect2(ORIGIN + Vector2(57.0 * CELL_W + 4.0, 25.0 * CELL_H), Vector2(8.0 * CELL_W, 8.0)), Color(0.0, 0.0, 0.0, 0.14), true)

	for r in range(ROWS):
		var row: Array = _grid[r]
		var py := ORIGIN.y + float(r + 1) * CELL_H - 3.0
		for c in range(COLS):
			var cell: Dictionary = row[c]
			var ch: String = cell["ch"]
			if ch == "" or ch == " ":
				continue
			if blink and r == 10 and (c == 31 or c == 33) and ch == "•":
				ch = "─"
			var px := ORIGIN.x + float(c) * CELL_W
			var col: Color = PAL.get(cell["col"], Color("#262b34"))
			draw_string(f, Vector2(px, py), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
