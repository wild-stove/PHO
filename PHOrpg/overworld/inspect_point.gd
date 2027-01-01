class_name InspectPoint
extends TriggerArea
## 大世界可按 [E] 调查的通用节点（路牌、地标、非战斗路人、隐藏装备拾取物共用）。
## - 可选纯字符画外观（art_lines，严格按 12×18 字符格绘制，零矢量框）；
## - 可选一次性拾取物品（pickup_item_id，如对标玩具刀的 CASIO fx-991CN CW）；
## - 按 E 后在底部 WorldCmdBar（cmd.exe 风格）逐条显示文案。

const INTERACT := "interact"
const BAR_GROUP := "world_cmd_bar"
const CELL_W := 12.0
const CELL_H := 18.0

@export var speaker: String = "观测"
@export var lines: PackedStringArray = PackedStringArray(["……"])
@export var prompt: String = "[E] 调查"
@export var art_lines: Array[String] = []
@export var art_color: Color = Color("#ffcb57")
## 可选具象小图标：
##   fx82ex     : CASIO fx-82EX（樱桃粉 ClassWiz）迷你计算器
##   fx991      : CASIO fx-991CN X 迷你计算器
##   lantern    : 暖光公式小路灯
##   papers     : 散落的草稿/押题纸堆
##   chalkboard : 斜靠的小黑板
##   flyer      : 贴在树干上的「圆辅导」小广告
##   bench      : 木质小长椅
##   critter_c  : 非战斗路人 +C
##   critter_ox : 非战斗路人 o(x)
##   critter_pi : 非战斗路人 π
##   critter_e  : 非战斗路人 e
@export var icon_id: String = ""
## 非空时表示一次性可拾取物品（拾取后入包并永久消失）
@export var pickup_item_id: String = ""
## 设为 true 时仅作为独立视觉小物件（如工业路灯），不触发 [E] 提示与调查
@export var decorative_only: bool = false

var _gate := InputGate.new()
var _time: float = 0.0
var _was_inside: bool = false

func _ready() -> void:
	super()
	z_index = 4
	if decorative_only:
		enabled = false
	exited.connect(func(_a: Node) -> void: queue_redraw())
	_gate.reset([INTERACT])
	_sync_pickup_state()
	queue_redraw()

func _pickup_key() -> String:
	return "pickup_" + pickup_item_id

func is_picked() -> bool:
	if pickup_item_id == "":
		return false
	return Progress.count(_pickup_key()) > 0 or Progress.inventory.has(pickup_item_id)

func _sync_pickup_state() -> void:
	if pickup_item_id == "":
		return
	var gone := is_picked()
	enabled = not gone
	visible = not gone
	queue_redraw()

func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	if decorative_only:
		_time += delta
		if icon_id != "" or not art_lines.is_empty():
			queue_redraw()
		return
	if not enabled:
		return
	_time += delta
	var now_in := inside_count() > 0
	if not art_lines.is_empty() or icon_id != "" or now_in or _was_inside:
		queue_redraw()
	_was_inside = now_in
	if not now_in:
		_gate.tick(INTERACT, false)
		return
	if GameState.top() != GameState.Mode.OVERWORLD:
		_gate.tick(INTERACT, Input.is_action_pressed(INTERACT))
		return
	if _gate.pressed_edge(INTERACT):
		_activate()

func _activate() -> void:
	var picked_name := ""
	if pickup_item_id != "" and not is_picked():
		Progress.inventory.add(pickup_item_id, 1)
		Progress.bump(_pickup_key())
		picked_name = ItemLibrary.display_name_of(pickup_item_id)
		_sync_pickup_state()
	var bar := get_tree().get_first_node_in_group(BAR_GROUP) as WorldCmdBar
	if bar == null:
		bar = get_tree().root.find_child("WorldCmdBar", true, false) as WorldCmdBar
	if bar != null:
		if picked_name != "":
			var am := get_node_or_null("/root/AudioManager")
			if am != null:
				am.call("play_sfx", "item_get", -3.0)
			if bar.has_method("show_toast"):
				bar.call("show_toast", "获得物品：%s" % picked_name, Color("#ffcb57"), 2.8)
		else:
			var am2 := get_node_or_null("/root/AudioManager")
			if am2 != null:
				am2.call("play_voice", speaker)
		bar.show_lines(speaker, lines)

func _draw() -> void:
	if not visible:
		return
	var f := NpcVisual._font()
	var bob := sin(_time * 2.4) * (2.5 if pickup_item_id != "" else 1.2)
	var pulse := 0.5 + 0.5 * sin(_time * 3.2)

	# 1. 具象迷你图标 / 置景道具 / 非战斗路人 / 纯字符画外观
	var top_y := -34.0
	match icon_id:
		"fx82ex":
			_draw_fx82ex_icon(f, bob, pulse)
			top_y = -62.0
		"fx991":
			_draw_fx991_icon(f, bob, pulse)
			top_y = -62.0
		"lantern":
			_draw_lantern(pulse)
			top_y = -76.0
		"papers":
			_draw_papers(f, pulse)
			top_y = -32.0
		"chalkboard":
			_draw_chalkboard(f)
			top_y = -56.0
		"flyer":
			_draw_flyer(f, pulse)
			top_y = -50.0
		"flyer_com":
			_draw_flyer_com(f, pulse)
			top_y = -48.0
		"ticker_timer":
			_draw_ticker_timer(f)
			top_y = -36.0
		"board_mech":
			_draw_board_mech(f)
			top_y = -56.0
		"lamp_mech":
			_draw_lamp_mech(pulse)
			top_y = -68.0
		"telescope":
			_draw_telescope(pulse)
			top_y = -58.0
		"bench":
			_draw_bench()
			top_y = -34.0
		"critter_c":
			_draw_critter(f, "+C", Color("#5ef2e6"), bob, pulse)
			top_y = -52.0
		"critter_ox":
			_draw_critter(f, "o(x)", Color("#c792ea"), bob, pulse)
			top_y = -52.0
		"critter_pi":
			_draw_critter(f, "π", Color("#ffcb57"), bob, pulse)
			top_y = -52.0
		"critter_e":
			_draw_critter(f, "e", Color("#7cf0b0"), bob, pulse)
			top_y = -52.0
		_:
			if not art_lines.is_empty():
				var rows := art_lines.size()
				var max_cols := 0
				for l in art_lines:
					max_cols = maxi(max_cols, String(l).length())
				var x0 := -float(max_cols) * 0.5 * CELL_W
				var y0 := -float(rows) * CELL_H + bob
				var col := art_color if pickup_item_id == "" else art_color.lerp(Color.WHITE, 0.25 * pulse)
				var shadow := Color(0.03, 0.03, 0.08, 0.72)
				for r in range(rows):
					var line := String(art_lines[r])
					var py := y0 + float(r + 1) * CELL_H - 3.0
					draw_string(f, Vector2(x0 + 1.0, py + 1.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, shadow)
					draw_string(f, Vector2(x0, py), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
				top_y = -float(rows) * CELL_H - 12.0

	# 2. 玩家进入范围时显示轻量 [E] 提示
	if inside_count() > 0 and enabled:
		var pw := f.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var py_hint := top_y
		var box := Rect2(-pw * 0.5 - 7.0, py_hint - 14.0, pw + 14.0, 20.0)
		draw_rect(box, Color(0.04, 0.06, 0.14, 0.90), true)
		draw_rect(box, Color("#5ef2e6"), false, 1.2)
		draw_string(f, Vector2(-pw * 0.5, py_hint), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f2f4ec"))

## 高辨识度迷你 CASIO fx-82EX（樱桃粉 ClassWiz 机身 + 无太阳能板 + 亮黄 DEL/AC 键 + 菱形方向键）
func _draw_fx82ex_icon(f: Font, bob: float, pulse: float) -> void:
	var cy := -26.0 + bob
	# 樱桃粉拾取微光环，在深蓝树干前一眼跳出
	draw_circle(Vector2(0.0, cy), 26.0 + 3.0 * pulse, Color(1.0, 0.44, 0.72, 0.16 + 0.08 * pulse))
	draw_arc(Vector2(0.0, cy), 25.0 + 2.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.62, 0.82, 0.55 + 0.25 * pulse), 1.4)

	var body := Rect2(-16.0, cy - 22.0, 32.0, 44.0)
	# 机身阴影 + 樱桃粉外壳 + 浅粉高光描边
	draw_rect(Rect2(body.position + Vector2(2.0, 2.0), body.size), Color(0.0, 0.0, 0.0, 0.55), true)
	draw_rect(body, Color("#df3a7c"), true)
	draw_rect(body, Color("#ffa6cb"), false, 1.6)

	# 顶部左白字 CASIO 细条 + 右上 fx-82EX 细条（无太阳能板！）
	draw_rect(Rect2(-12.5, cy - 19.2, 10.5, 2.6), Color("#ffffff"), true)
	draw_rect(Rect2(5.5, cy - 19.0, 7.0, 2.0), Color("#ffd6e7"), true)
	# 屏幕上方浅粉 CLASSWIZ 细标
	draw_rect(Rect2(-6.0, cy - 15.6, 12.0, 1.3), Color("#ffb8d6"), true)

	# 高分辨率自然书写点阵 LCD 屏（浅薄荷灰白底）
	var lcd := Rect2(-12.5, cy - 13.0, 25.0, 11.0)
	draw_rect(lcd, Color("#d4e7d6"), true)
	draw_rect(lcd, Color("#7d1f47"), false, 1.0)
	draw_string(f, Vector2(-11.5, cy - 4.4), "82EX", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#18241c"))

	# 顶部 4 颗深玫红圆键 + ClassWiz 标志性中央菱形四向方向键
	var dpad := PackedVector2Array([
		Vector2(0.0, cy - 0.6),
		Vector2(4.6, cy + 3.0),
		Vector2(0.0, cy + 6.6),
		Vector2(-4.6, cy + 3.0),
	])
	draw_colored_polygon(dpad, Color("#a31f55"))
	for i in range(4):
		draw_line(dpad[i], dpad[(i + 1) % 4], Color("#ff9cc4"), 1.0)
	draw_circle(Vector2(0.0, cy + 3.0), 1.3, Color("#6b1136"))
	for sx in [-11.0, -7.2, 7.2, 11.0]:
		draw_circle(Vector2(sx, cy + 2.4), 1.5, Color("#8c1948"))

	# 下半部同色粉键阵 + 右上角两颗极其显眼的亮黄色 DEL / AC 键
	for row in range(3):
		for col in range(5):
			var kx := -12.2 + float(col) * 5.0
			var ky := cy + 8.6 + float(row) * 4.0
			var kcol := Color("#f472a7")
			if row == 0 and (col == 3 or col == 4):
				kcol = Color("#f7df4a") # 标志性亮黄色 DEL 与 AC 键
			elif row == 2 and col == 4:
				kcol = Color("#ff99c2")
			draw_rect(Rect2(kx, ky, 3.8, 2.7), kcol, true)

	# 右上角闪烁小星芒（拾取物视觉提示）
	var sp := Vector2(18.0, cy - 22.0)
	var sl := 3.5 + 2.0 * pulse
	draw_line(sp + Vector2(-sl, 0.0), sp + Vector2(sl, 0.0), Color("#fff08a"), 1.4)
	draw_line(sp + Vector2(0.0, -sl), sp + Vector2(0.0, sl), Color("#fff08a"), 1.4)

## 高辨识度迷你 CASIO fx-991CN X 计算器（深炭黑机身 + 银边 + 绿灰液晶屏 + 太阳能条 + 圆盘方向键 + 经典按键阵）
func _draw_fx991_icon(f: Font, bob: float, pulse: float) -> void:
	var cy := -26.0 + bob
	# 底部拾取微光环，一眼从深蓝树干前跳出来
	draw_circle(Vector2(0.0, cy), 26.0 + 3.0 * pulse, Color(1.0, 0.82, 0.34, 0.14 + 0.08 * pulse))
	draw_arc(Vector2(0.0, cy), 25.0 + 2.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.84, 0.40, 0.45 + 0.25 * pulse), 1.4)

	var body := Rect2(-16.0, cy - 22.0, 32.0, 44.0)
	# 机身阴影 + 深炭黑外壳 + 浅银边框
	draw_rect(Rect2(body.position + Vector2(2.0, 2.0), body.size), Color(0.0, 0.0, 0.0, 0.55), true)
	draw_rect(body, Color("#1f2430"), true)
	draw_rect(body, Color("#dce3ee"), false, 1.6)

	# 顶部白字 CASIO 细条 + 右上角太阳能板
	draw_rect(Rect2(-12.0, cy - 19.0, 11.0, 3.0), Color("#c6d0e0"), true)
	draw_rect(Rect2(3.0, cy - 19.5, 9.0, 4.0), Color("#3b2824"), true)
	draw_rect(Rect2(3.0, cy - 19.5, 9.0, 4.0), Color("#8c7a72"), false, 0.8)

	# 经典绿灰高分辨率点阵 LCD 屏（ClassWiz）
	var lcd := Rect2(-12.5, cy - 13.5, 25.0, 11.5)
	draw_rect(lcd, Color("#b9d6b0"), true)
	draw_rect(lcd, Color("#3a4840"), false, 1.0)
	draw_string(f, Vector2(-10.5, cy - 4.5), "991", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#172219"))

	# ClassWiz 标志性中央圆形方向键 + 两侧功能圆键
	draw_circle(Vector2(0.0, cy + 3.0), 4.0, Color("#4a5368"))
	draw_arc(Vector2(0.0, cy + 3.0), 4.0, 0.0, TAU, 16, Color("#9aa6bc"), 1.0)
	for sx in [-10.0, -6.5, 6.5, 10.0]:
		draw_circle(Vector2(sx, cy + 2.5), 1.5, Color("#8a95aa"))

	# 下半部白色数字键阵 + 橙色 AC/DEL 键 + 蓝色 = 键
	for row in range(3):
		for col in range(4):
			var kx := -11.5 + float(col) * 6.2
			var ky := cy + 9.0 + float(row) * 4.0
			var kcol := Color("#e8edf5")
			if row == 0 and col == 3:
				kcol = Color("#f08830") # 标志性橙色 AC 键
			elif row == 2 and col == 3:
				kcol = Color("#58b8ff") # 蓝色 = 键
			draw_rect(Rect2(kx, ky, 4.4, 2.6), kcol, true)

	# 右上角闪烁小星芒（拾取物视觉提示）
	var sp := Vector2(18.0, cy - 22.0)
	var sl := 3.5 + 2.0 * pulse
	draw_line(sp + Vector2(-sl, 0.0), sp + Vector2(sl, 0.0), Color("#ffe875"), 1.4)
	draw_line(sp + Vector2(0.0, -sl), sp + Vector2(0.0, sl), Color("#ffe875"), 1.4)

## 暖光公式小路灯（给暗夜高树平台增加温暖视觉锚点）
func _draw_lantern(pulse: float) -> void:
	var lamp := Vector2(10.0, -52.0)
	draw_circle(lamp, 36.0 + 5.0 * pulse, Color(1.0, 0.78, 0.36, 0.10 + 0.05 * pulse))
	draw_circle(lamp, 18.0 + 2.0 * pulse, Color(1.0, 0.84, 0.48, 0.22 + 0.08 * pulse))
	# 底座与灯柱
	draw_line(Vector2(-8.0, 0.0), Vector2(8.0, 0.0), Color("#8c96ad"), 3.0)
	draw_line(Vector2(0.0, 0.0), Vector2(0.0, -60.0), Color("#7a859e"), 2.4)
	draw_line(Vector2(0.0, -60.0), Vector2(12.0, -60.0), Color("#7a859e"), 2.2)
	draw_line(Vector2(10.0, -60.0), Vector2(10.0, -56.0), Color("#c2c9d8"), 1.4)
	# 灯笼主体
	var box := Rect2(5.0, -56.0, 10.0, 12.0)
	draw_rect(box, Color("#ffe38a"), true)
	draw_rect(box, Color("#594622"), false, 1.4)
	draw_circle(lamp, 3.2, Color("#fffbe6"))

## 散落的草稿纸 / 演草纸堆（微风轻晃一角）
func _draw_papers(f: Font, pulse: float) -> void:
	var sway := sin(_time * 2.1) * 1.4
	draw_rect(Rect2(-18.0, -6.0, 24.0, 6.0), Color("#d6d8cc"), true)
	draw_rect(Rect2(-18.0, -6.0, 24.0, 6.0), Color("#6e7366"), false, 1.0)
	draw_rect(Rect2(-6.0, -11.0, 22.0, 7.0), Color("#edf0e4"), true)
	draw_rect(Rect2(-6.0, -11.0, 22.0, 7.0), Color("#7d8476"), false, 1.0)
	# 飘起的一小页草稿
	var p3 := Rect2(-12.0 + sway, -18.0 - pulse * 1.5, 16.0, 9.0)
	draw_rect(p3, Color("#f7f8f0"), true)
	draw_rect(p3, Color("#858c7e"), false, 1.0)
	draw_string(f, p3.position + Vector2(2.0, 7.5), "dx", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#3a465c"))

## 斜靠的小黑板（写着淡粉笔公式）
func _draw_chalkboard(f: Font) -> void:
	var frame := Rect2(-22.0, -40.0, 44.0, 32.0)
	draw_line(Vector2(-16.0, -8.0), Vector2(-20.0, 0.0), Color("#a87d4b"), 2.4)
	draw_line(Vector2(16.0, -8.0), Vector2(20.0, 0.0), Color("#a87d4b"), 2.4)
	draw_rect(frame, Color("#1a2b26"), true)
	draw_rect(frame, Color("#b58954"), false, 2.2)
	draw_string(f, Vector2(-16.0, -27.0), "∫f(x)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#d9e8e0"))
	draw_string(f, Vector2(-14.0, -15.0), "=F+C", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffe38a"))

## 第 1 关专属：「质心」白底蓝字竞赛简章传单（不再复用第 0 关圆辅导）
func _draw_flyer_com(f: Font, pulse: float) -> void:
	draw_rect(Rect2(-15.0, -34.0, 32.0, 28.0), Color(0.0, 0.0, 0.0, 0.35), true)
	var r := Rect2(-17.0, -36.0, 32.0, 28.0)
	draw_rect(r, Color("#f2efe4"), true)
	draw_rect(r, Color("#1f5a8f"), false, 1.8)
	draw_rect(Rect2(-15.0, -34.0, 28.0, 7.0), Color("#1f5a8f"), true)
	draw_string(f, Vector2(-10.0, -28.0), "质心", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#ffffff"))
	draw_string(f, Vector2(-13.0, -14.0), "r_c", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.12, 0.35, 0.56, 0.75 + 0.25 * pulse))

## 第 1 关专属：电磁打点计时器 + 拖出点距渐宽的纸带
func _draw_ticker_timer(f: Font) -> void:
	draw_rect(Rect2(-24.0, -4.0, 52.0, 10.0), Color(0.0, 0.0, 0.0, 0.35), true)
	# 拖出的白色纸带 + 点距渐宽的打点（直观体现加速度 a！）
	draw_rect(Rect2(-26.0, -14.0, 34.0, 10.0), Color("#f2efe4"), true)
	draw_rect(Rect2(-26.0, -14.0, 34.0, 10.0), Color("#6d685c"), false, 1.0)
	for dx in [-23.0, -19.0, -13.0, -5.0, 4.0]:
		draw_circle(Vector2(dx, -9.0), 1.4, Color("#1b2230"))
	# 3/4 铁壳计时器主机（顶盖 + 正面立面）
	draw_rect(Rect2(4.0, -24.0, 22.0, 12.0), Color("#586882"), true)
	draw_rect(Rect2(4.0, -12.0, 22.0, 10.0), Color("#2c374a"), true)
	draw_rect(Rect2(4.0, -24.0, 22.0, 22.0), Color("#a8b8d0"), false, 1.2)
	draw_circle(Vector2(15.0, -18.0), 2.5, Color("#e8a838"))

## 第 1 关专属：力学小黑板（斜面受力简图，不再复用第 0 关 ∫f(x)）
func _draw_board_mech(f: Font) -> void:
	var frame := Rect2(-22.0, -42.0, 44.0, 32.0)
	draw_line(Vector2(-16.0, -10.0), Vector2(-20.0, 0.0), Color("#7d6245"), 2.4)
	draw_line(Vector2(16.0, -10.0), Vector2(20.0, 0.0), Color("#7d6245"), 2.4)
	draw_rect(frame, Color("#1a2b26"), true)
	draw_rect(frame, Color("#a67d4e"), false, 2.0)
	# 简笔斜面 + 滑块 + F=ma
	draw_line(Vector2(-16.0, -16.0), Vector2(14.0, -16.0), Color("#d9e8e0"), 1.2)
	draw_line(Vector2(14.0, -16.0), Vector2(14.0, -32.0), Color("#d9e8e0"), 1.2)
	draw_line(Vector2(-16.0, -16.0), Vector2(14.0, -32.0), Color("#d9e8e0"), 1.2)
	draw_string(f, Vector2(-17.0, -29.0), "F=ma", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ffe38a"))

## 第 1 关专属：独立工业路灯小物件（暗锻铁+赤铜双色高对比 + 阶梯底座 + 鹅颈斜撑 + 伞形灯罩笼）
func _draw_lamp_mech(pulse: float) -> void:
	var c_ink := Color("#0a0c12")       # 深锻铁描边（与冷灰地板拉开明暗轮廓）
	var c_iron := Color("#1c1a22")      # 铸铁本体
	var c_bronze := Color("#c77d42")    # 暖赤铜高光/包箍（与冷蓝灰地面形成暖冷色相强对比）
	var c_brass := Color("#e8b86d")     # 亮黄铜边缘
	var c_glow := Color("#ffbe42").lerp(Color("#fff4cc"), 0.35 * pulse)

	# 紧贴底座的地面接触阴影
	draw_rect(Rect2(-13.0, -2.0, 26.0, 7.0), Color(0.02, 0.03, 0.06, 0.62), true)
	# 阶梯铸铁基座 + 暖铜腰箍
	draw_rect(Rect2(-11.0, -6.0, 22.0, 6.0), c_iron, true)
	draw_rect(Rect2(-11.0, -6.0, 22.0, 6.0), c_ink, false, 1.4)
	draw_rect(Rect2(-8.0, -12.0, 16.0, 6.0), c_iron, true)
	draw_rect(Rect2(-8.0, -12.0, 16.0, 6.0), c_bronze, false, 1.2)
	# 锥形立柱（下粗上细）+ 中段黄铜卡环
	draw_rect(Rect2(-4.0, -32.0, 8.0, 20.0), c_iron, true)
	draw_line(Vector2(-4.0, -32.0), Vector2(-4.0, -12.0), c_bronze, 1.6)
	draw_line(Vector2(4.0, -32.0), Vector2(4.0, -12.0), c_ink, 1.4)
	draw_rect(Rect2(-6.0, -35.0, 12.0, 4.0), c_bronze, true)
	draw_rect(Rect2(-6.0, -35.0, 12.0, 4.0), c_ink, false, 1.0)
	draw_rect(Rect2(-2.5, -56.0, 5.0, 21.0), c_iron, true)
	draw_line(Vector2(-2.5, -56.0), Vector2(-2.5, -35.0), c_brass, 1.2)
	# 工业鹅颈悬臂 + 斜角桁架撑杆 + 顶端避雷针尖
	draw_line(Vector2(0.0, -56.0), Vector2(0.0, -62.0), c_brass, 2.0)
	draw_line(Vector2(-2.0, -56.0), Vector2(6.0, -62.0), c_bronze, 3.0)
	draw_line(Vector2(6.0, -62.0), Vector2(16.0, -62.0), c_bronze, 3.0)
	draw_line(Vector2(16.0, -62.0), Vector2(16.0, -56.0), c_bronze, 2.4)
	draw_line(Vector2(2.0, -45.0), Vector2(12.0, -61.0), c_iron, 2.2)
	draw_line(Vector2(2.0, -45.0), Vector2(12.0, -61.0), c_bronze, 1.0)
	# 宽檐伞形灯罩（强辨识度剪影）
	var hood := PackedVector2Array([
		Vector2(6.0, -52.0), Vector2(16.0, -58.0), Vector2(26.0, -52.0)
	])
	draw_colored_polygon(hood, c_iron)
	draw_polyline(PackedVector2Array([Vector2(6.0, -52.0), Vector2(16.0, -58.0), Vector2(26.0, -52.0), Vector2(6.0, -52.0)]), c_brass, 1.4)
	# 倒梯形玻璃灯笼 + 锻铁护栏 + 亮灯芯 + 底部尖坠
	var cage := PackedVector2Array([
		Vector2(9.0, -52.0), Vector2(23.0, -52.0), Vector2(20.0, -39.0), Vector2(12.0, -39.0)
	])
	draw_colored_polygon(cage, c_glow)
	draw_polyline(PackedVector2Array([Vector2(9.0, -52.0), Vector2(23.0, -52.0), Vector2(20.0, -39.0), Vector2(12.0, -39.0), Vector2(9.0, -52.0)]), c_ink, 1.6)
	draw_line(Vector2(16.0, -52.0), Vector2(16.0, -39.0), c_ink, 1.2)
	draw_rect(Rect2(13.0, -49.0, 6.0, 6.0), Color("#fffdf0"), true)
	draw_line(Vector2(16.0, -39.0), Vector2(16.0, -35.0), c_bronze, 2.0)

## 第 1 关专属：观景台黄铜望远镜（明确视觉锚点，斜指东北方远景装置）
func _draw_telescope(pulse: float) -> void:
	var c_ink := Color("#0a0c12")
	var c_iron := Color("#1c1a22")
	var c_bronze := Color("#c77d42")
	var c_brass := Color("#f0c26e")
	var c_lens := Color("#5ef2e6").lerp(Color("#ffffff"), 0.35 * pulse)

	# 底座接触阴影
	draw_rect(Rect2(-14.0, -2.0, 28.0, 6.0), Color(0.02, 0.03, 0.06, 0.58), true)
	# 铸铁三脚架 + 中心立轴
	draw_line(Vector2(0.0, -26.0), Vector2(-11.0, 0.0), c_ink, 4.2)
	draw_line(Vector2(0.0, -26.0), Vector2(-11.0, 0.0), c_bronze, 1.8)
	draw_line(Vector2(0.0, -26.0), Vector2(11.0, 0.0), c_ink, 4.2)
	draw_line(Vector2(0.0, -26.0), Vector2(11.0, 0.0), c_bronze, 1.8)
	draw_line(Vector2(0.0, -26.0), Vector2(0.0, 1.0), c_iron, 3.0)
	draw_circle(Vector2(0.0, -27.0), 4.5, c_bronze)
	draw_arc(Vector2(0.0, -27.0), 4.5, 0.0, TAU, 12, c_ink, 1.4)
	# 斜指右上方的阶梯式黄铜镜筒
	var tube := PackedVector2Array([
		Vector2(-13.0, -23.0), Vector2(15.0, -39.0),
		Vector2(19.0, -31.0), Vector2(-10.0, -17.0),
	])
	draw_colored_polygon(tube, c_bronze)
	draw_polyline(PackedVector2Array([tube[0], tube[1], tube[2], tube[3], tube[0]]), c_ink, 1.6)
	# 镜筒高光边 + 铜箍
	draw_line(Vector2(-11.0, -22.0), Vector2(14.0, -37.0), c_brass, 1.6)
	draw_line(Vector2(1.0, -31.0), Vector2(4.0, -24.0), c_brass, 2.2)
	# 物镜反光点（青色星芒）
	draw_circle(Vector2(17.0, -35.0), 3.6, c_lens)
	draw_arc(Vector2(17.0, -35.0), 3.6, 0.0, TAU, 12, c_ink, 1.2)

## 贴在树干上的「圆辅导」牛皮癣小广告
func _draw_flyer(f: Font, pulse: float) -> void:
	var r := Rect2(-16.0, -38.0, 32.0, 28.0)
	draw_rect(r, Color("#b82626"), true)
	draw_rect(r, Color("#ffe352"), false, 1.5)
	draw_string(f, Vector2(-12.0, -25.0), "圆辅导", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ffe866"))
	draw_string(f, Vector2(-11.0, -14.0), "保过!", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.8 + 0.2 * pulse))

## 木质休息长椅
func _draw_bench() -> void:
	draw_rect(Rect2(-24.0, -18.0, 48.0, 5.0), Color("#b58954"), true)
	draw_rect(Rect2(-24.0, -10.0, 48.0, 4.0), Color("#c99d66"), true)
	draw_line(Vector2(-20.0, -18.0), Vector2(-20.0, 0.0), Color("#6e502c"), 2.4)
	draw_line(Vector2(20.0, -18.0), Vector2(20.0, 0.0), Color("#6e502c"), 2.4)

## 可爱的非战斗数学小路人（眨眼 + 微微起伏 + 符号头顶标）
func _draw_critter(f: Font, tag: String, col: Color, bob: float, pulse: float) -> void:
	var cy := -14.0 + bob
	var blink := fmod(_time, 3.8) > 3.62
	draw_circle(Vector2(0.0, 0.0), 9.0, Color(0.0, 0.0, 0.0, 0.28))
	draw_circle(Vector2(0.0, cy), 12.0, Color(0.08, 0.11, 0.20, 0.92))
	draw_arc(Vector2(0.0, cy), 12.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.78 + 0.20 * pulse), 1.8)
	var face := "-_-" if blink else "·_·"
	var fw := f.get_string_size(face, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(f, Vector2(-fw * 0.5, cy + 4.0), face, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f2f4ec"))
	var tw := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(f, Vector2(-tw * 0.5, cy - 16.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
