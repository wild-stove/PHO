class_name ArenaView
extends Node2D
## 战场可视（参考《三角符文》可读性方案）：
##   1. 外围：低对比缓慢斜向滚动的深靛坐标网格（压住大地图字符干扰，保留空间氛围）
##   2. 盒内：96% 不透明深靛黑纯底 + 极淡参考十字，彻底隔绝大地图字符穿帮，确保弹幕与活体 NPC 100% 清晰
##   3. 边框：外微光 + 锐利亮框 + 四角卡标 + 行动碎片 (#)

const GRID_STEP := 48.0
const GRID_SPEED := Vector2(14.0, 10.0)
const GRID_COLOR := Color(0.32, 0.42, 0.72, 0.14)
const BOX_FILL := Color(0.022, 0.024, 0.062, 0.96)
const BOX_GLOW := Color(0.369, 0.949, 0.902, 0.18)
const BOX_BORDER := Color(0.68, 0.82, 0.98, 0.95)
const BOX_CORNER := Color(0.369, 0.949, 0.902, 0.95)
const INNER_AXIS := Color(0.45, 0.56, 0.82, 0.06)

var session: BattleSession
var arena: Rect2 = Rect2(190.0, 140.0, 900.0, 460.0)
var _grid_offset: Vector2 = Vector2.ZERO
var _atmo_t: float = 0.0
## 菜单关闭后恢复战斗前的倒计时预告（1.0 -> 0.0；<= 0 不显示）
var _resume_ratio: float = 0.0
var _resume_focus: Vector2 = Vector2.ZERO
var _exit_orb_active: bool = false
var _exit_orb_pos: Vector2 = Vector2.ZERO
var _exit_orb_col: Color = Color("ffcb57")
## 蓝奇点重力方向切换 0.6s 预告（ratio > 0 时在目标盒壁画亮蓝警示带与指向箭头）
var _grav_warn_ratio: float = 0.0
var _grav_warn_dir: Vector2 = Vector2.DOWN
## 首个教学怪（int_face）尚未吃过 # 前的直观引导
var guide_fragment_enabled: bool = false
var guide_player_pos: Vector2 = Vector2.ZERO
## 独立的顶层绘制子节点 (z_index=12)，确保 # 行动碎片与聚焦环永远画在 NpcVisual(2) 与 Bullets(5) 之上、Menu(50) 之下
var _overlay: Node2D = null

func _ready() -> void:
	_ensure_overlay()

func _ensure_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		return
	_overlay = Node2D.new()
	_overlay.name = "FragmentOverlay"
	_overlay.z_index = 12
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

func _redraw_all() -> void:
	queue_redraw()
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_redraw()

func set_arena(r: Rect2) -> void:
	arena = r
	_redraw_all()

func set_session(s: BattleSession) -> void:
	session = s
	_ensure_overlay()
	_redraw_all()

func set_resume_cue(ratio: float, focus_pos: Vector2) -> void:
	_resume_ratio = clampf(ratio, 0.0, 1.0)
	_resume_focus = focus_pos
	_redraw_all()

func set_exit_orb(active_v: bool, pos: Vector2 = Vector2.ZERO, col: Color = Color("ffcb57")) -> void:
	_exit_orb_active = active_v
	_exit_orb_pos = pos
	_exit_orb_col = col
	_redraw_all()

func set_gravity_warning(ratio: float, dir: Vector2 = Vector2.DOWN) -> void:
	_grav_warn_ratio = clampf(ratio, 0.0, 1.0)
	_grav_warn_dir = dir
	_redraw_all()

func _process(delta: float) -> void:
	var spd_mul := 1.0
	if _is_fusion_phase() == 1:
		spd_mul = 1.25
	elif _is_fusion_phase() >= 2:
		spd_mul = 1.65
	_atmo_t += delta
	_grid_offset.x = fposmod(_grid_offset.x + GRID_SPEED.x * spd_mul * delta, GRID_STEP)
	_grid_offset.y = fposmod(_grid_offset.y + GRID_SPEED.y * spd_mul * delta, GRID_STEP)
	_redraw_all()

## 返回融合体当前阶段 (0/1/2)；非融合体战返回 -1
func _is_fusion_phase() -> int:
	if session == null or session.primary_definition() == null:
		return -1
	if session.primary_definition().id != "fusion":
		return -1
	return session.enemy.phase_index if session.enemy != null else 0

func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)

	var f_phase := _is_fusion_phase()
	var grid_col := GRID_COLOR
	var glow_col := BOX_GLOW
	var border_col := BOX_BORDER
	var corner_col := BOX_CORNER
	if f_phase == 0:
		# 融合体阶段 1（∂主导）：深绯红网格与偏导氛围
		grid_col = Color(0.58, 0.24, 0.38, 0.16)
		glow_col = Color(0.95, 0.34, 0.48, 0.20)
		border_col = Color(0.96, 0.64, 0.74, 0.94)
		corner_col = Color(1.0, 0.42, 0.56, 0.96)
	elif f_phase == 1:
		# 融合体阶段 2（∫主导）：清冷青碧网格与积分累积氛围
		grid_col = Color(0.24, 0.56, 0.64, 0.18)
		glow_col = Color(0.37, 0.95, 0.90, 0.22)
		border_col = Color(0.60, 0.92, 0.96, 0.96)
		corner_col = Color(0.37, 0.95, 0.90, 0.98)
	elif f_phase >= 2:
		# 融合体阶段 3（傅里叶融合终极）：青金双色加速频域网格
		grid_col = Color(0.72, 0.56, 0.28, 0.20)
		glow_col = Color(1.0, 0.80, 0.34, 0.24)
		border_col = Color(1.0, 0.86, 0.54, 0.96)
		corner_col = Color(1.0, 0.80, 0.34, 0.98)

	# 1) 外围三角符文式缓慢斜向滚动网格（低对比，零干扰）
	var x := _grid_offset.x - GRID_STEP
	while x <= vp.x + GRID_STEP:
		draw_line(Vector2(x, 0.0), Vector2(x, vp.y), grid_col, 1.0)
		x += GRID_STEP
	var y := _grid_offset.y - GRID_STEP
	while y <= vp.y + GRID_STEP:
		draw_line(Vector2(0.0, y), Vector2(vp.x, y), grid_col, 1.0)
		y += GRID_STEP

	# 2) 战场盒内：高不透明深色纯底，彻底隔绝底层大地图 ASCII 树字符干扰
	draw_rect(arena, BOX_FILL, true)
	var center := arena.get_center()
	draw_line(Vector2(arena.position.x + 12.0, center.y), Vector2(arena.end.x - 12.0, center.y), INNER_AXIS, 1.0)
	draw_line(Vector2(center.x, arena.position.y + 12.0), Vector2(center.x, arena.end.y - 12.0), INNER_AXIS, 1.0)

	# 2b) 融合体三阶段背景符号密度随阶段递增（低透明度，绝不抢弹幕可读性）
	if f_phase >= 0:
		_draw_fusion_atmosphere(f_phase)

	# 3) 外微光 + 锐利主边框 + 四角卡标
	draw_rect(arena.grow(2.0), glow_col, false, 5.0)
	draw_rect(arena, border_col, false, 2.5)
	var tick := 12.0
	var p0 := arena.position
	var p1 := arena.end
	draw_line(p0, p0 + Vector2(tick, 0.0), corner_col, 3.0)
	draw_line(p0, p0 + Vector2(0.0, tick), corner_col, 3.0)
	draw_line(Vector2(p1.x, p0.y), Vector2(p1.x - tick, p0.y), corner_col, 3.0)
	draw_line(Vector2(p1.x, p0.y), Vector2(p1.x, p0.y + tick), corner_col, 3.0)
	draw_line(Vector2(p0.x, p1.y), Vector2(p0.x + tick, p1.y), corner_col, 3.0)
	draw_line(Vector2(p0.x, p1.y), Vector2(p0.x, p1.y - tick), corner_col, 3.0)
	draw_line(p1, p1 - Vector2(tick, 0.0), corner_col, 3.0)
	draw_line(p1, p1 - Vector2(0.0, tick), corner_col, 3.0)

func _draw_fusion_atmosphere(f_phase: int) -> void:
	var fnt := NpcVisual._font()
	var pool: Array
	var count: int
	var col: Color
	if f_phase == 0:
		pool = ["∂", "x", "y", "f"]
		count = 10
		col = Color(0.95, 0.42, 0.56, 0.09)
	elif f_phase == 1:
		pool = ["∫", "a", "b", "d", "F"]
		count = 16
		col = Color(0.37, 0.95, 0.90, 0.11)
	else:
		pool = ["∫", "∂", "ω", "e", "i", "π", "∞"]
		count = 24
		col = Color(1.0, 0.80, 0.34, 0.13)
	for k in range(count):
		var seed_f := float(k + 1) * 1.6180339
		var ux := fposmod(seed_f * 0.73 + _atmo_t * (0.018 if f_phase < 2 else 0.032) * (1.0 if k % 2 == 0 else -1.0), 1.0)
		var uy := fposmod(seed_f * 0.41 - _atmo_t * (0.022 if f_phase < 2 else 0.040), 1.0)
		var pt := arena.position + Vector2(28.0 + ux * (arena.size.x - 56.0), 28.0 + uy * (arena.size.y - 56.0))
		var ch := String(pool[k % pool.size()])
		draw_string(fnt, pt, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 18 + (k % 3) * 6, col)
	if f_phase >= 2:
		# 阶段 3 专属：上下内边缘极淡傅里叶谐波装饰线
		var segs := 32
		var prev_top := Vector2(arena.position.x + 14.0, arena.position.y + 18.0)
		var prev_bot := Vector2(arena.position.x + 14.0, arena.end.y - 18.0)
		for s in range(1, segs + 1):
			var u := float(s) / float(segs)
			var xx := lerpf(arena.position.x + 14.0, arena.end.x - 14.0, u)
			var dy := sin(u * TAU * 3.0 - _atmo_t * 3.2) * 5.0
			var cur_top := Vector2(xx, arena.position.y + 18.0 + dy)
			var cur_bot := Vector2(xx, arena.end.y - 18.0 - dy)
			draw_line(prev_top, cur_top, Color(1.0, 0.80, 0.34, 0.16), 1.2)
			draw_line(prev_bot, cur_bot, Color(0.37, 0.95, 0.90, 0.16), 1.2)
			prev_top = cur_top
			prev_bot = cur_bot

func _draw_overlay() -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	if session != null:
		var fnt := NpcVisual._font()
		for f in session.fragments:
			if f.taken or f.is_expired():
				continue
			var lr: float = f.life_ratio()
			var c := Color(1.0, 0.85, 0.30)
			if lr < 0.25:
				c = c.lerp(Color(1.0, 0.42, 0.45), 0.45 + 0.35 * sin(f.age * 16.0))
			if f.age < 0.35:
				var pt: float = f.age / 0.35
				_overlay.draw_arc(f.pos, f.radius + pt * 22.0, 0.0, TAU, 24, Color(c.r, c.g, c.b, (1.0 - pt) * 0.75), 1.8)
			_overlay.draw_circle(f.pos, f.radius, Color(c.r, c.g, c.b, 0.24))
			_overlay.draw_arc(f.pos, f.radius, 0.0, TAU, 24, Color(c.r, c.g, c.b, 0.36), 1.4)
			_overlay.draw_arc(f.pos, f.radius, -PI * 0.5, -PI * 0.5 + TAU * lr, 24, c, 2.6)
			var fs := maxi(int(round(22.0 * (f.radius / 14.0))), 16)
			var glyph_size := fnt.get_char_size(f.ch.unicode_at(0), fs)
			var off := Vector2(-glyph_size.x * 0.5, glyph_size.y * 0.34)
			_overlay.draw_char_outline(fnt, f.pos + off, f.ch, fs, 3, Color(c.r, c.g, c.b, 0.92))
			_overlay.draw_char(fnt, f.pos + off, f.ch, fs, c.lerp(Color.WHITE, 0.7))

		# 首个怪第一回合尚未拾取任何 # 前，给最近碎片画淡金色引导虚线与提示框
		if guide_fragment_enabled and not session.frozen:
			var best_f = null
			var best_d := INF
			for f in session.fragments:
				if f.taken or f.is_expired():
					continue
				var dd := guide_player_pos.distance_to(f.pos)
				if dd < best_d:
					best_d = dd
					best_f = f
			if best_f != null:
				var seg: Vector2 = best_f.pos - guide_player_pos
				var dist := seg.length()
				if dist > 36.0:
					var dir := seg / dist
					var d := 20.0
					while d < dist - 22.0:
						var p0 := guide_player_pos + dir * d
						var p1 := guide_player_pos + dir * minf(d + 8.0, dist - 22.0)
						_overlay.draw_line(p0, p1, Color(1.0, 0.85, 0.32, 0.58), 1.6)
						d += 15.0
				var pulse_g := 0.5 + 0.5 * sin(_atmo_t * 5.0)
				var gtip := "移动触碰 # 行动"
				var gw2 := fnt.get_string_size(gtip, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var bw := gw2 + 18.0
				var bh := 24.0
				var bx := clampf(best_f.pos.x - bw * 0.5, arena.position.x + 8.0, arena.end.x - bw - 8.0)
				var by := clampf(best_f.pos.y - 44.0 - 3.0 * pulse_g, arena.position.y + 8.0, arena.end.y - bh - 8.0)
				_overlay.draw_rect(Rect2(bx, by, bw, bh), Color(0.05, 0.08, 0.14, 0.90), true)
				_overlay.draw_rect(Rect2(bx, by, bw, bh), Color(1.0, 0.85, 0.32, 0.92), false, 1.5)
				_overlay.draw_string(fnt, Vector2(bx + 9.0, by + 17.0), gtip, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.96, 0.82, 1.0))

	# 4) 菜单关闭后的恢复缓冲环（参考《三角符文》行动结算 -> 聚焦恢复预告）
	if _resume_ratio > 0.001:
		var r_shrink := 16.0 + _resume_ratio * 46.0
		var cyan := Color(0.369, 0.949, 0.902, 0.85)
		var gold := Color(1.0, 0.80, 0.34, 0.92)
		_overlay.draw_arc(_resume_focus, r_shrink, 0.0, TAU, 36, Color(cyan.r, cyan.g, cyan.b, 0.35 + (1.0 - _resume_ratio) * 0.55), 2.0)
		_overlay.draw_arc(_resume_focus, 20.0, -PI * 0.5, -PI * 0.5 + TAU * _resume_ratio, 32, gold, 2.5)

	# 5) 战后收尾可吃离场节点（与剧情舞台同一套脉冲圆环视觉语言）
	if _exit_orb_active:
		var fnt2 := NpcVisual._font()
		var pulse := 0.5 + 0.5 * sin(_atmo_t * 5.0)
		var ripple := fmod(_atmo_t * 1.1, 1.0)
		var c2 := _exit_orb_col
		_overlay.draw_arc(_exit_orb_pos, 20.0 + ripple * 22.0, 0.0, TAU, 32, Color(c2.r, c2.g, c2.b, (1.0 - ripple) * 0.55), 1.6)
		_overlay.draw_circle(_exit_orb_pos, 17.0 + pulse * 2.0, Color(c2.r, c2.g, c2.b, 0.18))
		_overlay.draw_circle(_exit_orb_pos, 14.0, Color(0.05, 0.06, 0.12, 0.92))
		_overlay.draw_arc(_exit_orb_pos, 14.0, 0.0, TAU, 28, c2, 2.0)
		var gw := fnt2.get_string_size("✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_overlay.draw_string(fnt2, Vector2(_exit_orb_pos.x - gw * 0.5, _exit_orb_pos.y + 6.5), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c2)

	# 6) 蓝奇点重力方向切换 0.6s 预告条（在目标盒壁边缘脉冲亮起）
	if _grav_warn_ratio > 0.001:
		var pulse_g := 0.55 + 0.45 * sin(_atmo_t * 22.0)
		var gcol := Color(0.31, 0.66, 1.0, (0.26 + 0.36 * pulse_g))
		var gline := Color(0.66, 0.86, 1.0, (0.65 + 0.35 * pulse_g))
		var band := 16.0
		var r_band := Rect2()
		if _grav_warn_dir == Vector2.DOWN:
			r_band = Rect2(arena.position.x, arena.end.y - band, arena.size.x, band)
		elif _grav_warn_dir == Vector2.UP:
			r_band = Rect2(arena.position.x, arena.position.y, arena.size.x, band)
		elif _grav_warn_dir == Vector2.LEFT:
			r_band = Rect2(arena.position.x, arena.position.y, band, arena.size.y)
		else:
			r_band = Rect2(arena.end.x - band, arena.position.y, band, arena.size.y)
		_overlay.draw_rect(r_band, gcol, true)
		_overlay.draw_rect(r_band, gline, false, 1.8)
		# 沿目标边画 5 枚指向箭头
		var perp := Vector2(-_grav_warn_dir.y, _grav_warn_dir.x)
		for k in range(5):
			var u := (float(k) + 0.5) / 5.0
			var c_pt := r_band.position + Vector2(
				r_band.size.x * (u if absf(_grav_warn_dir.y) > 0.5 else 0.5),
				r_band.size.y * (0.5 if absf(_grav_warn_dir.y) > 0.5 else u)
			)
			var tip := c_pt + _grav_warn_dir * 5.0
			var b0 := c_pt - _grav_warn_dir * 4.0 + perp * 6.0
			var b1 := c_pt - _grav_warn_dir * 4.0 - perp * 6.0
			_overlay.draw_colored_polygon(PackedVector2Array([tip, b0, b1]), gline)
