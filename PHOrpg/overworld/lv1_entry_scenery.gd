class_name Lv1EntryScenery
extends Node2D
## 第 1 章《惯性牢笼》入口场景（当前作为第 0 章 Demo 结束后的「感谢游玩 Demo」占位场景）。

const COL_BG := Color("#0a0d18")
const COL_GRID := Color(0.16, 0.22, 0.36, 0.32)
const COL_FLOOR := Color("#161d30")
const COL_FLOOR_LINE := Color("#5ef2e6")
const COL_CYAN := Color("#5ef2e6")
const COL_GOLD := Color("#ffcc55")
const COL_IVORY := Color("#f5eedc")
const COL_DIM := Color("#8a95b4")
const COL_CARD_BG := Color(0.06, 0.08, 0.14, 0.90)

const FLOOR_Y := 550.0
const DRIFT_GLYPHS := ["v = const", "F = 0", "Δp = 0", "x(t)", "惯性", "ΣF = 0"]

var _time: float = 0.0
var _room_cam: Camera2D = null

func _ready() -> void:
	_room_cam = Camera2D.new()
	_room_cam.name = "RoomCamera"
	_room_cam.position = Vector2(640.0, 360.0)
	add_child(_room_cam)
	_room_cam.make_current()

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

func _draw() -> void:
	var f := NpcVisual._font()
	# 1. 深靛夜空背景与微弱惯性参考系网格
	draw_rect(Rect2(-320.0, -240.0, 1920.0, 1200.0), COL_BG, true)
	for x in range(0, 1281, 64):
		draw_line(Vector2(float(x), 0.0), Vector2(float(x), FLOOR_Y), COL_GRID, 1.0)
	for y in range(64, int(FLOOR_Y), 64):
		draw_line(Vector2(0.0, float(y)), Vector2(1280.0, float(y)), COL_GRID, 1.0)

	# 2. 匀速水平漂浮的惯性符号（预告第 1 章《惯性牢笼》基调）
	for i in range(DRIFT_GLYPHS.size()):
		var g: String = DRIFT_GLYPHS[i]
		var spd := 18.0 + float(i % 3) * 8.0
		var gx := fposmod(140.0 + float(i) * 210.0 + _time * spd, 1340.0) - 30.0
		var gy := 78.0 + float(i % 3) * 56.0
		draw_string(f, Vector2(gx, gy), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.37, 0.95, 0.90, 0.22))

	# 3. 地面平台与双线刻度
	draw_rect(Rect2(-320.0, FLOOR_Y, 1920.0, 400.0), COL_FLOOR, true)
	draw_line(Vector2(0.0, FLOOR_Y), Vector2(1280.0, FLOOR_Y), COL_FLOOR_LINE, 2.0)
	draw_line(Vector2(0.0, FLOOR_Y + 6.0), Vector2(1280.0, FLOOR_Y + 6.0), Color(0.37, 0.95, 0.90, 0.28), 1.0)
	for tx in range(32, 1280, 64):
		draw_line(Vector2(float(tx), FLOOR_Y), Vector2(float(tx), FLOOR_Y + 10.0), Color(0.37, 0.95, 0.90, 0.35), 1.0)

	# 4. 左侧返回第 0 章的淡青光门标识
	var pulse := 0.55 + 0.45 * sin(_time * 2.6)
	var gate_rect := Rect2(56.0, FLOOR_Y - 142.0, 80.0, 142.0)
	draw_rect(gate_rect, Color(0.37, 0.95, 0.90, 0.08 * pulse), true)
	draw_rect(gate_rect, Color(0.37, 0.95, 0.90, 0.65), false, 1.5)
	_draw_centered(f, "← 高树", 96.0, FLOOR_Y - 154.0, 14, Color(0.37, 0.95, 0.90, 0.85))

	# 4.5 中央可调查观测终端立柱（与 InspectDemoTerminal 对齐于 x=640）
	draw_rect(Rect2(634.0, FLOOR_Y - 26.0, 12.0, 26.0), Color("#253048"), true)
	draw_rect(Rect2(616.0, FLOOR_Y - 56.0, 48.0, 32.0), Color("#101626"), true)
	draw_rect(Rect2(616.0, FLOOR_Y - 56.0, 48.0, 32.0), COL_CYAN, false, 1.6)
	var cur_col := COL_GOLD if int(_time * 2.4) % 2 == 0 else Color(1.0, 0.80, 0.34, 0.35)
	draw_string(f, Vector2(624.0, FLOOR_Y - 35.0), ">_", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cur_col)

	# 5. 中央「感谢游玩 Demo」与第 1 章占位铭牌
	var card := Rect2(290.0, 152.0, 700.0, 250.0)
	draw_rect(card, COL_CARD_BG, true)
	draw_rect(card, COL_CYAN, false, 2.0)
	draw_rect(card.grow(-6.0), Color(1.0, 0.80, 0.34, 0.35), false, 1.0)

	_draw_centered(f, "C:\\PHO\\LV1>  DEMO END  //  PLACEHOLDER", 640.0, 192.0, 14, COL_DIM)
	_draw_centered(f, "感谢游玩《PHO》第 0 章 Demo", 640.0, 244.0, 30, COL_GOLD)
	draw_line(Vector2(380.0, 266.0), Vector2(900.0, 266.0), Color(0.37, 0.95, 0.90, 0.35), 1.0)
	_draw_centered(f, "下一章：第 1 章 · 惯性牢笼（开发中）", 640.0, 306.0, 20, COL_IVORY)
	_draw_centered(f, "「一切物体在没有受到外力作用时，总保持匀速直线运动或静止状态。」", 640.0, 342.0, 14, Color(0.82, 0.87, 0.96, 0.78))
	_draw_centered(f, "[E] 调查下方终端   ·   [Esc] 打开菜单 / 返回主界面   ·   [←] 回到高树", 640.0, 382.0, 14, COL_CYAN)

func _draw_centered(f: Font, text: String, cx: float, y: float, size: int, col: Color) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(f, Vector2(cx - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
