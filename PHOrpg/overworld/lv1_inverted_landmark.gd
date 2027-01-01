class_name Lv1InvertedLandmark
extends Node2D
## 第 1 关《惯性牢笼》倒立回廊 · 巨型下沉卡皮察激振井与实感倒立摆地标（z_index = -2，严格还原 CPhO 40 决 T2 图 2a）。
## - 360×252px 栅格化下沉激振井（12×18 砌块井沿 + 双竖直钢导轨 + 往复偏心滑块 O + 巨型匀质刚性细杆）；
## - 物理方程：θ̈ = -(3 / 2l)·(g - ω²·A·cos(ωt))·sin(θ) - γ·θ̇，临界稳定频率 ω_c = √(4gl / 3A²) ≈ 25.82 rad/s；
## - 拉动起摆杠杆施加 0.35s 真实向上机械推力臂把细杆从底部摆起后松手：
##     · ω < ω_c：摆至顶峰后失稳倾倒回 θ = 0；
##     · ω > ω_c：落入 θ = π 卡皮察有效势阱，在高频微颤中稳稳倒立并自动升起北方断桥。

const CELL_W := 12.0
const CELL_H := 18.0
const PIT_W := 360.0
const PIT_H := 252.0

const G_ACC := 9.8
const ROD_L := 1.0
const AMP_A := 0.14
const OMEGA_C := 25.82
const OMEGA_MIN := 8.0
const OMEGA_MAX := 46.0
const DAMP_GAMMA := 1.15

const C_PIT_BG := Color("#0a0f1c")
const C_PIT_WALL := Color("#151e30")
const C_STEEL := Color("#6a7d9e")
const C_SHAFT := Color("#9db4d8")
const C_ROD := Color("#efe6d2")
const C_BRASS := Color("#d99a4e")
const C_AMBER := Color("#f0b43c")
const C_CYAN := Color("#5ef2e6")
const C_RUST := Color("#b86342")

var drive_omega: float = 14.0
var _theta: float = 0.08
var _theta_dot: float = 0.0
var _phase: float = 0.0
var _kick_timer: float = 0.0
var _bridge_open: bool = false

func _ready() -> void:
	z_index = -2
	queue_redraw()

func set_drive_omega(val: float) -> void:
	drive_omega = clampf(val, OMEGA_MIN, OMEGA_MAX)
	queue_redraw()

func is_above_critical() -> bool:
	return drive_omega > OMEGA_C

func is_inverted_stable() -> bool:
	if _kick_timer > 0.0:
		return false
	var err := absf(wrapf(_theta - PI, -PI, PI))
	return is_above_critical() and err < 0.42 and absf(_theta_dot) < 4.5

## 真实底部起摆：施加 0.35s 向上机械推臂力矩，将细杆从当前角度平滑摆至顶峰后松手交由卡皮察 ODE 演化
func kick_rod() -> Dictionary:
	_kick_timer = 0.52
	queue_redraw()
	return {
		"above_critical": is_above_critical(),
		"drive_omega": drive_omega,
		"omega_c": OMEGA_C,
	}

func _process(delta: float) -> void:
	var dt := minf(delta, 0.04)
	var sub := 16
	var h := dt / float(sub)
	var coeff := 1.5 / ROD_L
	for _i in range(sub):
		_phase = fmod(_phase + drive_omega * h, TAU)
		if _kick_timer > 0.0:
			_kick_timer = maxf(0.0, _kick_timer - h)
			# 机械推臂平滑将细杆从底部摆到顶峰附近（π - 0.14），松手时留下微小余速交由卡皮察方程判定稳/不稳
			var target := PI - 0.14
			var err_t := wrapf(target - _theta, -PI, PI)
			var torque := err_t * 120.0 - _theta_dot * 15.0
			_theta_dot += torque * h
			_theta = wrapf(_theta + _theta_dot * h, -PI, PI)
		else:
			var eff_g := G_ACC - (drive_omega * drive_omega) * AMP_A * cos(_phase)
			var acc := -coeff * eff_g * sin(_theta) - DAMP_GAMMA * _theta_dot
			_theta_dot += acc * h
			_theta = wrapf(_theta + _theta_dot * h, -PI, PI)

	var stable_now := is_inverted_stable()
	if stable_now != _bridge_open:
		_bridge_open = stable_now
		_sync_bridge_gate()
	queue_redraw()

func _sync_bridge_gate() -> void:
	var p := get_parent()
	if p == null:
		return
	var gate := p.get_node_or_null("NorthBridgeGate")
	if gate != null and gate.has_method("set_open"):
		gate.call("set_open", _bridge_open)

func _draw() -> void:
	var f := NpcVisual._font()
	var stable := is_inverted_stable()
	var high_freq := is_above_critical()
	var hw := PIT_W * 0.5
	var hh := PIT_H * 0.5

	# 1) 下沉激振井内壁与动态字符共振底纹（纯 12×18 字符画工艺，对标 lv1_plain 巨摆油池）
	draw_rect(Rect2(-hw, -hh, PIT_W, PIT_H), C_PIT_BG, true)
	var cols := int(PIT_W / CELL_W)
	var rows := int(PIT_H / CELL_H)
	for r in range(rows):
		var py := -hh + float(r) * CELL_H
		for c in range(cols):
			var px := -hw + float(c) * CELL_W
			if r < 2:
				var wbg := C_PIT_WALL.lightened(0.06) if r == 0 else C_PIT_WALL.darkened(0.18)
				var ch := "▓" if (c % 3 == 0) else ("│" if r == 1 else "▒")
				draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), wbg, true)
				draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#3a4866"))
			else:
				# 井底机械格栅 + 随激振频率 ω 向外扩散的字符震波纹（≈ / ·）
				var d := Vector2(px + 6.0, py + 9.0).length()
				var wave_p := fposmod(d - _phase * 6.0, 54.0)
				if wave_p < 8.5 and high_freq:
					var wch := "≈" if (c % 2 == 0) else "~"
					draw_string(f, Vector2(px, py + CELL_H - 3.0), wch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.37, 0.95, 0.90, 0.28))
				elif (c % 3 == 0) and (r % 2 == 0):
					draw_string(f, Vector2(px, py + CELL_H - 3.0), "┼", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#182238"))
				elif (c + r) % 5 == 0:
					draw_string(f, Vector2(px, py + CELL_H - 3.0), "·", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#1c2840"))

	# 2) 纯字符画重型铸铁激振机架（双竖直钢导轨 + 上下铆接横梁 + 往复偏心滑块 O）
	var z_px := roundf(-cos(_phase) * 14.0)
	var pivot := Vector2(0.0, -10.0 + z_px)
	var col_frame_bg := Color("#232d42")
	var col_frame_fg := Color("#8b9ec2")
	var col_accent := C_CYAN if stable else (C_AMBER if high_freq else C_BRASS)

	# 顶横梁（10 字符对称覆盖双导轨 -72..+72）
	draw_rect(Rect2(-72.0, -90.0, 144.0, CELL_H), Color("#2d3952"), true)
	draw_string(f, Vector2(-70.0, -90.0 + CELL_H - 3.0), "╔══╦══╦══╗", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_ROD)
	# 双侧竖直钢导轨（6 行高）
	for row_i in range(6):
		var ry := -72.0 + float(row_i) * CELL_H
		draw_rect(Rect2(-72.0, ry, 24.0, CELL_H), col_frame_bg, true)
		draw_rect(Rect2(48.0, ry, 24.0, CELL_H), col_frame_bg, true)
		var rail_ch := "║▓" if (row_i % 2 == 0) else "║▒"
		var rail_r := "▓║" if (row_i % 2 == 0) else "▒║"
		draw_string(f, Vector2(-72.0, ry + CELL_H - 3.0), rail_ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_frame_fg)
		draw_string(f, Vector2(48.0, ry + CELL_H - 3.0), rail_r, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_frame_fg)
	# 底部偏心驱动座
	draw_rect(Rect2(-72.0, 36.0, 144.0, CELL_H), Color("#2d3952"), true)
	draw_string(f, Vector2(-70.0, 36.0 + CELL_H - 3.0), "╠═╩════╩═╣", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_frame_fg)
	draw_rect(Rect2(-72.0, 54.0, 144.0, CELL_H), Color("#1b2336"), true)
	draw_string(f, Vector2(-70.0, 54.0 + CELL_H - 3.0), "╚══▓██▓══╝", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_RUST)

	# 往复连杆（底部电机连到滑块 O）
	var stem_steps := 4
	for si in range(1, stem_steps):
		var sy := lerpf(44.0, pivot.y + 8.0, float(si) / float(stem_steps))
		draw_string(f, Vector2(-6.0, sy), "║", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_BRASS)

	# 往复偏心滑块横梁 O（随 z(t) = A·cos(ωt) 上下高频跳动！）
	draw_rect(Rect2(-54.0, pivot.y - 9.0, 108.0, CELL_H), Color("#2b1f12") if not stable else Color("#122e38"), true)
	draw_string(f, Vector2(-54.0, pivot.y + 6.0), "╠══[◉]══╣", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_accent)
	draw_rect(Rect2(16.0, pivot.y - 26.0, 18.0, 16.0), Color("#0b101d", 0.9), true)
	draw_string(f, Vector2(19.0, pivot.y - 12.0), "O", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#fff8e6"))

	# 左侧纯字符 z(t) 竖直激振箭头（高对比度骨白标签，与地面装饰符号彻底拉开层级！）
	var ax := -106.0
	var col_z := Color("#3df5ea") if high_freq else Color("#ffb82e")
	draw_string(f, Vector2(ax, -44.0), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_z)
	draw_string(f, Vector2(ax, -26.0), "║", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_z)
	draw_string(f, Vector2(ax, -8.0), "║", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_z)
	draw_string(f, Vector2(ax, 10.0), "║", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_z)
	draw_string(f, Vector2(ax, 28.0), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col_z)
	draw_rect(Rect2(ax - 52.0, -21.0, 44.0, 22.0), Color("#0b101d", 0.92), true)
	draw_rect(Rect2(ax - 52.0, -21.0, 44.0, 22.0), col_z.darkened(0.25), false, 1.4)
	draw_string(f, Vector2(ax - 46.0, -4.0), "z(t)", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#fff8e6"))

	# 竖直向下参考字符虚线（θ = 0 基准）
	for k in range(1, 5):
		draw_string(f, Vector2(-4.0, pivot.y + float(k) * 18.0 + 4.0), "┆", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.66, 0.85, 0.35))

	# 3) 动态纯字符画巨型刚性细杆与配重端（随实时 θ(t) 逐格动态渲染，对标 lv1_plain 巨摆！）
	var rod_px := 84.0
	var tip := pivot + Vector2(sin(_theta) * rod_px, cos(_theta) * rod_px)
	var col_rod := C_CYAN if stable else (C_AMBER if high_freq else C_ROD)
	var dir_v := (tip - pivot).normalized()
	var seg_ch := "│"
	if absf(dir_v.x) > 0.86:
		seg_ch = "═"
	elif absf(dir_v.y) > 0.86:
		seg_ch = "║"
	elif dir_v.x * dir_v.y > 0.0:
		seg_ch = "\\"
	else:
		seg_ch = "/"

	# 细杆逐格字符阴影 + 字符主体
	for s in range(1, 8):
		var sp := pivot.lerp(tip, float(s) / 8.0)
		draw_rect(Rect2(sp.x - 6.0, sp.y - 9.0, 12.0, 16.0), Color("#0a0f1c", 0.78), true)
		draw_string(f, sp + Vector2(-5.0, 5.0), seg_ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col_rod)
	# 细杆末端字符配重块（36×28px 粗粝字符锤头，对标 lv1_plain 的 ▓█▓ / █m█）
	draw_rect(Rect2(tip.x - 16.0 + 4.0, tip.y - 12.0 + 4.0, 32.0, 26.0), Color(0.0, 0.0, 0.0, 0.55), true)
	draw_rect(Rect2(tip.x - 16.0, tip.y - 12.0, 32.0, 26.0), Color("#102933") if stable else Color("#2b1e0c"), true)
	draw_string(f, tip + Vector2(-16.0, -1.0), "▓█▓", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col_rod)
	draw_string(f, tip + Vector2(-16.0, 11.0), "█◉█" if stable else "█●█", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, C_ROD)

	# 4) 井南侧高饱和度实心字符转速仪表槽（█ 高饱和发光格 + 高对比 ω 标牌）
	var segs := 18
	var ratio := clampf((drive_omega - OMEGA_MIN) / (OMEGA_MAX - OMEGA_MIN), 0.0, 1.0)
	var crit_seg := int(roundf(((OMEGA_C - OMEGA_MIN) / (OMEGA_MAX - OMEGA_MIN)) * float(segs)))
	var lit := int(roundf(ratio * float(segs)))
	var bar_x := -114.0
	var bar_y := hh - 28.0
	draw_rect(Rect2(bar_x - 36.0, bar_y - 3.0, 278.0, 24.0), Color("#0d1322"), true)
	draw_rect(Rect2(bar_x - 36.0, bar_y - 3.0, 278.0, 24.0), Color("#5c7399"), false, 1.6)
	draw_string(f, Vector2(bar_x - 28.0, bar_y + 14.0), "ω", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#fff8e6"))
	draw_string(f, Vector2(bar_x - 10.0, bar_y + 14.0), "[", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#b8c9e6"))
	for s in range(segs):
		var sx := bar_x + 4.0 + float(s) * CELL_W
		if s == crit_seg:
			draw_string(f, Vector2(sx, bar_y + 14.0), "┃", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#ffffff"))
		elif s < lit:
			var sc := Color("#3df5ea") if s >= crit_seg else Color("#ffb82e")
			draw_rect(Rect2(sx + 1.0, bar_y + 2.0, CELL_W - 2.5, 14.0), sc, true)
		else:
			draw_rect(Rect2(sx + 1.0, bar_y + 2.0, CELL_W - 2.5, 14.0), Color("#1e2b45"), true)
	draw_string(f, Vector2(bar_x + 6.0 + float(segs) * CELL_W, bar_y + 14.0), "]", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#b8c9e6"))
