class_name Lv1RotaryLandmark
extends Node2D
## 第 1 关《惯性牢笼》旋转回廊 · 独立动态地标层（z_index = -2，严格还原 CPhO 42 复 T6 图 6a）。
## 物理构型（3D 双圆锥转速仪）：
##   - 竖直转轴 z 垂直立于光滑底面，由上下固定光滑轴承 A（+h）与 B（-h）约束；
##   - 转轴中点 O 装有水平铰链与扭转盘簧 kθ，长为 2l 的匀质细杆两端固定质点 a（上）与 b（下），
##     细杆与竖直 z 轴夹角为 θ，随竖直转轴以角速度 ω 绕 z 轴旋转，在空间扫出上下双圆锥！
##   - 轻敲细杆增大张角 θ（θ₁=28° -> θ₂=48° -> θ₃=70°）：上下轨迹圆半径 r=l·sinθ 增大、
##     竖直高度 z=±l·cosθ 压低，由角动量守恒 L_z = Iω 导致转速 ω 显著降低，并伴随第 (2) 问的微幅章动。

const CELL_W := 12.0
const CELL_H := 18.0
const PIT_RX := 256.0
const Y_SQUASH := 0.78
const PIT_RY := PIT_RX * Y_SQUASH

const C_PIT_BG := Color("#0a101d")
const C_RING := Color("#2c3c5c")
const C_SHAFT := Color("#9db4d8")
const C_BEARING := Color("#5c6e91")
const C_AMBER := Color("#f0b43c")
const C_BONE := Color("#efe6d2")
const C_CYAN := Color("#5ef2e6")

## CPhO 42 复 T6 第 (2) 问严格动力学：
## - 状态变量：(δ, δ̇)，满足小幅简谐章动方程 δ̈ + ω₁² δ + γ δ̇ = 0，θ(t) = θ₀ + δ(t)；
## - 每次在正西窗口对小球 a 施加向外瞬时冲量，严格产生角速度增量 δ̇⁺ = δ̇⁻ + Δδ̇（第 (2)(i) 问）：
##     · 顺势敲击（细杆正在向外摆动 δ̇ > 0）：同相叠加，章动振幅 A = √(δ² + (δ̇/ω₁)²) 实打实变大（像推秋千！）；
##     · 逆势敲击（细杆正在向内回摆 δ̇ < 0）：反相抵消，章动振幅反而减小！
## - 由角动量守恒 L_z = I(θ)·ω = const，严格按 ω(t) = ω₀ · sin²(θ₀) / sin²(θ(t)) 周期变速！
const THETA_0 := 0.72          # 平衡张角 θ₀ ≈ 41°
const OMEGA_0 := 2.40          # 稳态角速度 ω₀
const OMEGA_1 := 0.45          # 章动简谐角频率 ω₁（周期 T₁ = 2π/ω₁ ≈ 14.0s，慢速谷底窗口充裕）
const IMPULSE_DV := 0.12       # 单次垂直冲击赋予的 Δθ̇（rad/s），单次振幅增量 ΔA = Δθ̇/ω₁ ≈ 0.27 rad
const NUT_DAMP := 0.006        # 极微弱粘滞阻尼（与低 ω₁ 保持高 Q 值，衰减缓慢）

var _delta: float = 0.0        # θ - θ₀
var _delta_dot: float = 0.0    # θ̇
var _phi: float = 0.55
var _time: float = 0.0
var _strike_flash: float = 0.0

func _ready() -> void:
	z_index = -2
	queue_redraw()

func nutation_amp() -> float:
	return sqrt(_delta * _delta + (_delta_dot / OMEGA_1) * (_delta_dot / OMEGA_1))

func current_theta() -> float:
	return THETA_0 + _delta

func current_omega() -> float:
	var s0 := sin(THETA_0)
	var st := maxf(absf(sin(current_theta())), 0.12)
	return OMEGA_0 * (s0 * s0) / (st * st)

## 归一化转速比 ω(t)/ω₀（< 0.70 时为明显的慢速通过窗口）
func omega_ratio() -> float:
	return current_omega() / OMEGA_0

## 判断小球 a 此刻是否正扫过正西冲击准星窗口（φ ≈ π）
func is_in_strike_window() -> bool:
	var diff := absf(wrapf(_phi - PI, -PI, PI))
	return diff <= 0.58

## 施加一次正西瞬时冲量：严格执行 δ̇⁺ = δ̇⁻ + Δθ̇（同相叠加加大振幅，反相抵消减小振幅！）
func try_strike() -> Dictionary:
	if is_in_strike_window():
		var amp_before := nutation_amp()
		_delta_dot += IMPULSE_DV
		var amp_after := nutation_amp()
		_strike_flash = 0.45
		queue_redraw()
		return {
			"hit": true,
			"amp_before": amp_before,
			"amp_after": amp_after,
			"pumped": amp_after > amp_before + 0.02,
		}
	_strike_flash = -0.25
	queue_redraw()
	return {"hit": false, "amp_before": nutation_amp(), "amp_after": nutation_amp(), "pumped": false}

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt
	# 半隐式欧拉子步积分简谐章动 δ̈ = -ω₁² δ - γ δ̇
	var sub := 4
	var h := dt / float(sub)
	for _i in range(sub):
		var acc := -(OMEGA_1 * OMEGA_1) * _delta - NUT_DAMP * _delta_dot
		_delta_dot += acc * h
		_delta += _delta_dot * h
	_phi = fmod(_phi + current_omega() * dt, TAU)
	if _strike_flash > 0.0:
		_strike_flash = maxf(0.0, _strike_flash - dt)
	elif _strike_flash < 0.0:
		_strike_flash = minf(0.0, _strike_flash + dt)
	queue_redraw()

## 将 3D 圆柱坐标 (x, y, z) 投影到 3/4 俯视屏幕坐标（z 轴竖直向上）
static func _proj3d(p: Vector3) -> Vector2:
	return Vector2(p.x, p.y * 0.46 - p.z * 0.84)

func _draw() -> void:
	var f := NpcVisual._font()
	# 1) 栅格化 3/4 椭圆下沉轴承井（12×18 字符格）
	var c0 := -int(ceilf(PIT_RX / CELL_W)) - 1
	var c1 := int(ceilf(PIT_RX / CELL_W)) + 1
	var r0 := -int(ceilf(PIT_RY / CELL_H)) - 1
	var r1 := int(ceilf(PIT_RY / CELL_H)) + 1
	for r in range(r0, r1 + 1):
		var wy := (float(r) + 0.5) * CELL_H
		var py := float(r) * CELL_H
		for c in range(c0, c1 + 1):
			var wx := (float(c) + 0.5) * CELL_W
			var px := float(c) * CELL_W
			var edist := Vector2(wx, wy / Y_SQUASH).length()
			if edist > PIT_RX + 14.0:
				continue
			if edist >= PIT_RX - 14.0:
				var rim_bg := Color("#394661") if wy < 0.0 else Color("#1c2436")
				var rim_fg := C_AMBER if (absi(c + r) % 7 == 0) else C_BONE.darkened(0.25)
				draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), rim_bg, true)
				draw_string(f, Vector2(px, py + CELL_H - 3.0), "▓" if wy < 0.0 else "▒", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, rim_fg)
			else:
				draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), C_PIT_BG, true)

	# 2) 底部光滑支撑面与参考十字
	var base_p := _proj3d(Vector3(0.0, 0.0, -148.0))
	draw_line(base_p + Vector2(-84.0, 0.0), base_p + Vector2(84.0, 0.0), C_RING.lightened(0.18), 2.0)
	for i in range(-4, 5):
		var hx := base_p.x + float(i) * 18.0
		draw_line(Vector2(hx, base_p.y), Vector2(hx - 7.0, base_p.y + 8.0), C_RING, 1.2)

	# 3) 计算 3D 双圆锥细杆端点 a（+l）与 b（-l）
	var rod_l := 132.0
	var th := current_theta()
	var rad := rod_l * sin(th)
	var zh := rod_l * cos(th)
	var p3_a := Vector3(rad * cos(_phi), rad * sin(_phi), zh)
	var p3_b := Vector3(-rad * cos(_phi), -rad * sin(_phi), -zh)
	var scr_o := _proj3d(Vector3.ZERO)
	var scr_a := _proj3d(p3_a)
	var scr_b := _proj3d(p3_b)

	# 上下两条 3D 水平圆锥轨迹虚线环（随 θ(t) 实时呼吸张合！处于慢速谷底时转为青光）
	var in_slow := omega_ratio() < 0.72
	var col_orbit := C_CYAN if in_slow else Color(0.94, 0.70, 0.28, 0.42)
	for z_ring in [zh, -zh]:
		var pts := PackedVector2Array()
		for k in range(49):
			var ang := float(k) * TAU / 48.0
			pts.append(_proj3d(Vector3(rad * cos(ang), rad * sin(ang), z_ring)))
		draw_polyline(pts, col_orbit, 1.5)

	# 4) 按前后深度排序绘制：后半段细杆 -> 竖直转轴 z 与上下轴承 A/B -> 前半段细杆
	var a_in_front := (p3_a.y > 0.0)
	if not a_in_front:
		_draw_half_rod(f, scr_o, scr_a, "a", false)
	else:
		_draw_half_rod(f, scr_o, scr_b, "b", false)

	# 竖直转轴 z（底面 -> 轴承 B -> 原点 O -> 轴承 A -> 顶部箭头）
	var z_top := _proj3d(Vector3(0.0, 0.0, 152.0))
	var z_bear_a := _proj3d(Vector3(0.0, 0.0, 118.0))
	var z_bear_b := _proj3d(Vector3(0.0, 0.0, -118.0))
	draw_line(base_p, z_top, C_SHAFT, 3.6)
	draw_line(z_top, z_top + Vector2(-5.0, 8.0), C_SHAFT, 2.0)
	draw_line(z_top, z_top + Vector2(5.0, 8.0), C_SHAFT, 2.0)
	draw_string(f, z_top + Vector2(8.0, 4.0), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, C_SHAFT)

	# 上下固定光滑轴承 A / B（经典套筒结构）
	for bpair in [[z_bear_a, "A"], [z_bear_b, "B"]]:
		var bp: Vector2 = bpair[0]
		var bl: String = bpair[1]
		draw_rect(Rect2(bp.x - 16.0, bp.y - 5.0, 32.0, 10.0), Color("#172033"), true)
		draw_rect(Rect2(bp.x - 16.0, bp.y - 5.0, 32.0, 10.0), C_BEARING, false, 1.8)
		draw_string(f, bp + Vector2(20.0, 4.0), bl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_SHAFT)

	# 原点 O 处的水平铰链与扭转盘簧 kθ：内端焊在竖直 z 轴，外端精确焊在细杆 (sinθ, cosθ) 上，随 _phi 同步 3D 旋转！
	var spiral := PackedVector2Array()
	var c_phi := cos(_phi)
	var s_phi := sin(_phi)
	var sa_start := PI * 0.5
	var sa_end := PI * 0.5 + TAU * 2.0 - th
	for i in range(36):
		var t := float(i) / 35.0
		var sa := lerpf(sa_start, sa_end, t)
		var sr := lerpf(4.0, 24.0, t)
		var r_plane := cos(sa) * sr
		var z_plane := sin(sa) * sr
		spiral.append(_proj3d(Vector3(r_plane * c_phi, r_plane * s_phi, z_plane)))
	draw_polyline(spiral, C_CYAN if in_slow else C_AMBER, 1.8)
	draw_circle(scr_o, 6.0, Color("#151c2e"))
	draw_arc(scr_o, 6.0, 0.0, TAU, 14, C_BONE, 1.8)
	draw_string(f, scr_o + Vector2(10.0, 16.0), "O", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_BONE)
	draw_string(f, scr_o + Vector2(12.0, -34.0), "θ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, C_CYAN)

	if a_in_front:
		_draw_half_rod(f, scr_o, scr_a, "a", true)
	else:
		_draw_half_rod(f, scr_o, scr_b, "b", true)

	# 5) 正西机械脉冲撞锤 + 紧凑准星（击打时活塞真实右冲，造型干净利落）
	var in_win := is_in_strike_window()
	var aim_pt := _proj3d(Vector3(-rad, 0.0, zh))
	var col_aim := C_CYAN if in_win else Color(0.55, 0.66, 0.84, 0.48)
	var punch := clampf(_strike_flash / 0.45, 0.0, 1.0) * 28.0 if _strike_flash > 0.0 else 0.0
	var mount_x := -PIT_RX + 10.0
	var tip_x := minf(mount_x + 44.0 + punch, aim_pt.x - 14.0)
	# 固定气缸基座 + 弹簧导向杆 + 铜制扁锤头
	draw_rect(Rect2(mount_x - 6.0, aim_pt.y - 11.0, 22.0, 22.0), Color("#253147"), true)
	draw_rect(Rect2(mount_x - 6.0, aim_pt.y - 11.0, 22.0, 22.0), C_BEARING, false, 1.8)
	draw_line(Vector2(mount_x + 16.0, aim_pt.y), Vector2(tip_x - 8.0, aim_pt.y), C_SHAFT, 3.2)
	draw_rect(Rect2(tip_x - 8.0, aim_pt.y - 9.0, 12.0, 18.0), C_CYAN if in_win else C_AMBER, true)
	draw_rect(Rect2(tip_x - 8.0, aim_pt.y - 9.0, 12.0, 18.0), Color("#0c111c"), false, 1.6)
	# 极简十字准星（仅在窗口内高亮）
	var r_ret := 14.0 if in_win else 11.0
	draw_arc(aim_pt, r_ret, 0.0, TAU, 20, col_aim, 2.0 if in_win else 1.2)
	for dir_v in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(aim_pt + dir_v * (r_ret - 3.0), aim_pt + dir_v * (r_ret + 4.0), col_aim, 1.6)
	if _strike_flash > 0.0:
		var fr := 14.0 + (0.45 - _strike_flash) * 65.0
		draw_arc(aim_pt, fr, 0.0, TAU, 24, Color(0.37, 0.95, 0.90, _strike_flash * 2.0), 2.8)
	elif _strike_flash < 0.0:
		draw_line(aim_pt + Vector2(-8, -8), aim_pt + Vector2(8, 8), Color("#e85d4a"), 2.2)
		draw_line(aim_pt + Vector2(-8, 8), aim_pt + Vector2(8, -8), Color("#e85d4a"), 2.2)

func _draw_half_rod(f: Font, orig: Vector2, tip: Vector2, lbl: String, in_front: bool) -> void:
	var col_rod := C_BONE if in_front else C_BONE.darkened(0.30)
	var col_bob := (C_CYAN if omega_ratio() < 0.72 else C_AMBER)
	if not in_front:
		col_bob = col_bob.darkened(0.28)
	draw_line(orig, tip, col_rod, 3.2 if in_front else 2.4)
	var r_bob := 12.0 if in_front else 9.5
	draw_circle(tip, r_bob, col_bob)
	draw_arc(tip, r_bob, 0.0, TAU, 18, Color("#0a0e18"), 1.8)
	draw_string(f, tip + Vector2(-4.0, 4.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#0a0e18"))
