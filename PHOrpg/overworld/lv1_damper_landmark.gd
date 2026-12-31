class_name Lv1DamperLandmark
extends Node2D
## CPhO 41 复 T1 图 1a 独立动态层（z_index = -2）：
## 凹陷阻尼油池 + 动态扩散字符波纹 + 左侧固定墙与水平伸缩大弹簧 k + 滚轮刚体大楼 M + 水平风力箭 F(t) + 反相摆臂 l 与摆锤 m。
## 独立成层，60 FPS 流畅驱动，前景静态地表层无需每帧重绘。

const CELL_W := 12.0
const CELL_H := 18.0
const OIL_RADIUS := 196.0

const C_OIL_BG := Color("#070d1c")
const C_OIL_RIM_BG := Color("#323a4d")
const C_OIL_RIM_FG := Color("#a8b4cc")
const C_OIL_WALL_BG := Color("#141d30")
const C_OIL_WALL_FG := Color("#4b5f85")
const C_OIL_WAVE := Color("#5ef2e6")
const C_WALL_TOP_BG := Color("#9e5a3c")
const C_WALL_TOP_FG := Color("#f0e6d2")
const C_WALL_FRONT_BG := Color("#522c22")
const C_CLIFF_BG := Color("#111622")
const C_RUST_FG := Color("#b86342")
const C_AMBER := Color("#f0b43c")
const C_BONE := Color("#efe6d2")

## 41 复 T1 连续调摆长：归一化摆长 l / (g/ω²) ∈ [0.42, 1.62]，反相吸振甜蜜点为 1.00 ± 0.09
@export var pendulum_length: float = 0.52
## 兼容只读档位（0 = 偏短 / 1 = 已调谐 l≈g/ω² / 2 = 偏长）
var pendulum_mode: int = 0

func is_tuned() -> bool:
	return absf(pendulum_length - 1.0) <= 0.09

func detune_ratio() -> float:
	if is_tuned():
		return 0.0
	return clampf(absf(pendulum_length - 1.0) / 0.55, 0.08, 1.0)

func set_pendulum_length(v: float) -> void:
	pendulum_length = clampf(v, 0.42, 1.62)
	pendulum_mode = 1 if is_tuned() else (0 if pendulum_length < 1.0 else 2)
	queue_redraw()

var _time: float = 0.0
var _wind_strength: float = 0.0
var _pit_cells: Array = [] # 预烘焙油池字符格（相对中心偏移）

func _ready() -> void:
	z_index = -2
	_bake_pit_cells()
	queue_redraw()

static func _h2(c: int, r: int) -> int:
	var h := c * 374761393 + r * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

func _bake_pit_cells() -> void:
	_pit_cells.clear()
	var c_lim := int(ceil((OIL_RADIUS + 24.0) / CELL_W))
	var r_lim := int(ceil((OIL_RADIUS + 24.0) / CELL_H))
	for r in range(-r_lim, r_lim + 1):
		var wy := (float(r) + 0.5) * CELL_H
		for c in range(-c_lim, c_lim + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var d := Vector2(wx, wy).length()
			if d > OIL_RADIUS + 20.0:
				continue
			var h := _h2(c + 200, r + 200)
			var bg := C_OIL_BG
			var fg := Color("#20304a")
			var ch := ""
			var is_oil := false
			if d > OIL_RADIUS - 4.0:
				bg = C_OIL_RIM_BG
				var ang := atan2(wy, wx)
				var band := int(floor((ang + PI) / 0.24)) % 2
				if wy > 120.0 and band == 0:
					fg = C_AMBER
					ch = "▓" if (h % 3 != 0) else "▒"
				else:
					fg = C_RUST_FG if (h % 7 == 0) else C_OIL_RIM_FG
					ch = "█" if (h % 5 == 0) else ("▓" if (h % 2 == 0) else "▒")
			elif d > OIL_RADIUS - 34.0 and wy < -36.0:
				bg = C_OIL_WALL_BG
				fg = C_OIL_WALL_FG
				ch = "║" if (c % 2 == 0) else ("▓" if (h % 3 == 0) else "▒")
			else:
				is_oil = true
				ch = "·" if (h % 9 == 0) else ""
			_pit_cells.append({
				"x": float(c) * CELL_W,
				"y": float(r) * CELL_H,
				"d": Vector2(wx, wy - 22.0).length(),
				"c": c,
				"r": r,
				"bg": bg,
				"fg": fg,
				"ch": ch,
				"oil": is_oil,
			})

func _process(delta: float) -> void:
	_time += delta
	var cycle := fmod(_time, 4.5)
	_wind_strength = sin((cycle / 1.8) * PI) if cycle < 1.8 else 0.0
	queue_redraw()

func _draw() -> void:
	var f := NpcVisual._font()
	# 1) 凹陷油池与动态扩散字符波纹
	for cv in _pit_cells:
		var cell: Dictionary = cv
		var px: float = cell["x"]
		var py: float = cell["y"]
		draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), cell["bg"], true)
		var ch: String = cell["ch"]
		var fg: Color = cell["fg"]
		if bool(cell["oil"]):
			var phase := fposmod(float(cell["d"]) - _time * 30.0, 50.0)
			if phase < 9.5:
				ch = "≈" if (int(cell["c"]) % 2 == 0) else "~"
				fg = C_OIL_WAVE
			elif phase < 16.0 and ((int(cell["c"]) + int(cell["r"])) % 3 == 0):
				ch = "·"
				fg = Color("#345078")
		if ch != "" and ch != " ":
			draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, fg)

	# 2) 41 复 T1 图 1a 动态高层阻尼系统（连续摆长响应：越接近 l = g/ω² 大楼振幅越小，进入甜蜜点归零！）
	var det := detune_ratio()
	var b_amp := 0.0 if is_tuned() else lerpf(2.5, 19.0, det)
	var b_dx := roundf((sin(_time * 1.9) * b_amp) / 2.0) * 2.0
	var len_t := clampf((pendulum_length - 0.42) / 1.20, 0.0, 1.0)
	var arm_len_y := lerpf(16.0, 102.0, len_t)
	var bob_amp := lerpf(68.0, 26.0, det)
	var bob_dx := -sin(_time * 1.9) * bob_amp
	var ox := -84.0 + b_dx
	var oy := -234.0

	# 左侧固定墙锚座 + 水平伸缩大弹簧 k
	var anchor_x := -210.0
	var spring_y := oy + 54.0
	for k in range(4):
		draw_rect(Rect2(anchor_x - 16.0, oy + 18.0 + float(k) * CELL_H, 18.0, CELL_H), C_WALL_FRONT_BG, true)
		draw_string(f, Vector2(anchor_x - 14.0, oy + 33.0 + float(k) * CELL_H), "▓║", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_WALL_TOP_FG)
	var sx0 := anchor_x + 4.0
	var sx1 := ox - 2.0
	var coils := 7
	var step_x := (sx1 - sx0) / float(coils)
	for i in range(coils):
		draw_string(f, Vector2(sx0 + float(i) * step_x, spring_y), "/\\", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, C_AMBER)
	draw_string(f, Vector2((sx0 + sx1) * 0.5 - 6.0, spring_y - 16.0), "k", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_BONE)

	# 右侧水平风力矢量箭头 F(t)
	var f_col := C_OIL_WAVE if _wind_strength > 0.1 else Color(0.37, 0.95, 0.90, 0.42)
	var fx := ox + 176.0
	draw_string(f, Vector2(fx, spring_y - 14.0), "F(t)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, f_col)
	draw_string(f, Vector2(fx, spring_y + 4.0), "◄═══", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, f_col)

	# 3/4 竖立刚体大楼框 M
	var t_rows := [
		{"bg": C_WALL_TOP_BG,   "fg": C_BONE,           "s": "██████████████"},
		{"bg": C_WALL_TOP_BG,   "fg": C_AMBER,          "s": "▓▀▀▀▓▀▀▀▀▓▀▀▀▓"},
		{"bg": C_WALL_FRONT_BG, "fg": Color("#e0a68b"), "s": "║╳║░║ M ║░║╳║"},
		{"bg": C_WALL_FRONT_BG, "fg": C_WALL_TOP_FG,    "s": "╠═╬═╬═══╬═╬═╣"},
		{"bg": C_WALL_FRONT_BG, "fg": Color("#c48b70"), "s": "║░║▓║░║░║▓║░║"},
		{"bg": C_CLIFF_BG,      "fg": Color("#8b98b5"), "s": "╚═╩═╩═╩═╩═╩═╝"},
	]
	draw_rect(Rect2(ox + 6.0, oy + float(t_rows.size()) * CELL_H, 168.0, 14.0), Color(0.0, 0.0, 0.0, 0.55), true)
	for i in range(t_rows.size()):
		var tr: Dictionary = t_rows[i]
		var ry := oy + float(i) * CELL_H
		draw_rect(Rect2(ox, ry, 168.0, CELL_H), tr["bg"], true)
		draw_string(f, Vector2(ox + 2.0, ry + CELL_H - 3.0), tr["s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tr["fg"])
	var bot_y := oy + float(t_rows.size()) * CELL_H
	draw_string(f, Vector2(ox + 18.0, bot_y + 13.0), "◉          ◉", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_BONE)

	# 刚性摆臂 l 与油池反相摆锤 m（摆长随 pendulum_mode 直观变化！）
	var piv := Vector2(b_dx, bot_y + 4.0)
	var bob := Vector2(bob_dx, arm_len_y)
	for s in range(1, 9):
		var sp := piv.lerp(bob, float(s) / 9.0)
		draw_string(f, sp + Vector2(-4.0, 5.0), "│" if absf(bob_dx) < 18.0 else ("/" if bob_dx < 0.0 else "\\"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_AMBER)
	draw_string(f, piv.lerp(bob, 0.52) + Vector2(12.0, 4.0), "l", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, C_BONE)
	draw_rect(Rect2(bob.x - 18.0, bob.y - 16.0, 36.0, 32.0), Color("#2b1e0c"), true)
	draw_string(f, bob + Vector2(-17.0, -2.0), "▓█▓", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_AMBER)
	draw_string(f, bob + Vector2(-17.0, 13.0), "█m█", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_BONE)
