class_name BattleAvatar
extends AgentBody
## 战斗里的玩家化身：**同一个 AgentBody**，只是换成俯视移动模型 + 竞技场四壁。
##
## 复用是有意的 —— 进出战斗的移动是同一套积分器，不是两份代码。
## 视觉概念：奇点（Singularity）—— 暗黑视界内核 + 白炽光子环 + 珊瑚品红吸积双弧 + 中心判定点，
## 与弹幕（冷青/蓝白）和 # 碎片（金黄）彻底错开色相，跨全 8 关保持唯一视觉锚点，外围修饰按章节切换。

signal gravity_dir_changed(new_dir: Vector2)

const GLYPH := "@"

const COL_CORE := Color("07030e")            ## 视界黑洞内核
const COL_PHOTON := Color("fff2f8")          ## 光子球白炽环
const COL_ACCRETION := Color("ff337a")       ## 高饱和珊瑚品红吸积盘（自由态独占色相）
const COL_ACCRETION_HI := Color("ff85b3")    ## 吸积弧高光
const COL_GRAV_BLUE := Color("4fa8ff")       ## 钴蓝吸积盘（重力平台态）
const COL_GRAV_HI := Color("a8dcff")         ## 钴蓝高光
const COL_ALERT := Color("ff4757")           ## 受击无敌闪烁警示色

const GRAV_COYOTE := 0.09
const GRAV_BUFFER := 0.10

## 章节轻量外环修饰（核心奇点全游戏统一，仅外围微饰随章切换）
@export var chapter_theme: String = "lv0"

## 蓝奇点重力控制 + 盒内平台跳跃参数（默认 false，第 0 关保持 100% 自由态不变）
var gravity_mode: bool = false
var gravity_dir: Vector2 = Vector2.DOWN
var gravity_accel: float = 680.0
var gravity_move_speed: float = 265.0
var gravity_jump_speed: float = 460.0
var gravity_max_fall: float = 620.0
var extra_air_jumps: int = 0
var arena_bounds: Rect2 = Rect2(190.0, 140.0, 900.0, 460.0)
var platforms: Array = []

var gravity_grounded: bool = false
var _air_jumps_left: int = 0
var _grav_coyote: float = 0.0
var _grav_buffer: float = 0.0
var _grav_jump_held: bool = false
var _riding_platform: BattlePlatform = null

## 重力切换预告（提前 0.6s 亮蓝边提示，随后瞬切方向）
var pending_gravity_dir: Vector2 = Vector2.ZERO
var gravity_warn_timer: float = 0.0
var gravity_warn_duration: float = 0.60

var invulnerable: bool = false
var _blink_t: float = 0.0
var _anim_t: float = 0.0
var _trail: Array[Vector2] = []
var _last_trail_pos: Vector2 = Vector2.ZERO
var _has_trail_pos: bool = false

func _ready() -> void:
	if resolver == null:
		resolver = MovementResolver.new(MovementModel.topdown_default())
	half_extent = Vector2(8.0, 8.0)
	add_to_group("battle_avatar")

func reset_visual_state() -> void:
	_trail.clear()
	_has_trail_pos = false
	_blink_t = 0.0

static func _cardinal_dir(d: Vector2) -> Vector2:
	if d.length_squared() < 0.01:
		return Vector2.DOWN
	if absf(d.x) > absf(d.y):
		return Vector2.RIGHT if d.x > 0.0 else Vector2.LEFT
	return Vector2.DOWN if d.y >= 0.0 else Vector2.UP

func set_gravity_mode(enabled: bool, dir: Vector2 = Vector2.DOWN) -> void:
	gravity_mode = enabled
	gravity_dir = _cardinal_dir(dir)
	pending_gravity_dir = Vector2.ZERO
	gravity_warn_timer = 0.0
	gravity_grounded = false
	_riding_platform = null
	_grav_coyote = 0.0
	_grav_buffer = 0.0
	_air_jumps_left = extra_air_jumps
	if not enabled:
		velocity = Vector2.ZERO
	queue_redraw()

func schedule_gravity_dir(new_dir: Vector2, warn_sec: float = 0.60) -> void:
	var cd := _cardinal_dir(new_dir)
	if warn_sec <= 0.0:
		pending_gravity_dir = Vector2.ZERO
		gravity_warn_timer = 0.0
		if gravity_dir != cd:
			gravity_dir = cd
			gravity_grounded = false
			_riding_platform = null
			gravity_dir_changed.emit(gravity_dir)
		return
	pending_gravity_dir = cd
	gravity_warn_duration = warn_sec
	gravity_warn_timer = warn_sec

func gravity_warn_ratio() -> float:
	if gravity_warn_timer <= 0.0 or gravity_warn_duration <= 0.0:
		return 0.0
	return clampf(gravity_warn_timer / gravity_warn_duration, 0.0, 1.0)

func _process(delta: float) -> void:
	# 轮询 + 手动边沿：注入输入不派发事件（计划坑 24）
	var input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	if gravity_mode:
		var anti_g := -gravity_dir
		var space_jump := (InputMap.has_action("jump") and Input.is_action_pressed("jump")) or Input.is_physical_key_pressed(KEY_SPACE)
		var jump_held_now := space_jump or (input.dot(anti_g) > 0.45)
		var jump_edge := jump_held_now and not _grav_jump_held
		_grav_jump_held = jump_held_now
		step_gravity(delta, input, jump_edge, jump_held_now)
	else:
		_grav_jump_held = false
		integrate(delta, input)
	_anim_t += delta
	_update_trail()
	if invulnerable:
		_blink_t += delta
	elif _blink_t > 0.0:
		_blink_t = 0.0
	queue_redraw()

## 蓝奇点重力控制 + 盒内平台跳跃步进（支持下/上/左/右四向重力，独立可单测）
func step_gravity(delta: float, input: Vector2, jump_pressed: bool, jump_held: bool) -> void:
	if delta <= 0.0:
		return
	# 1) 处理重力切换 0.6s 预告倒计时
	if gravity_warn_timer > 0.0:
		gravity_warn_timer = maxf(0.0, gravity_warn_timer - delta)
		if gravity_warn_timer <= 0.0 and pending_gravity_dir != Vector2.ZERO:
			var next_d := pending_gravity_dir
			pending_gravity_dir = Vector2.ZERO
			if gravity_dir != next_d:
				gravity_dir = next_d
				gravity_grounded = false
				_riding_platform = null
				# Undertale Sans 风格重力猛摔：切向瞬间赋予贴壁冲量，干脆利落落向新底壁
				velocity = next_d * 520.0
				gravity_dir_changed.emit(gravity_dir)

	var n_dir := _cardinal_dir(gravity_dir)          # 重力正方向（局部“向下”）
	var t_dir := Vector2(-n_dir.y, n_dir.x)          # 与重力垂直的切向轴（局部“水平”）

	# 2) 若正踩在移动踏板上，跟随踏板位移
	if gravity_grounded and _riding_platform != null and is_instance_valid(_riding_platform):
		global_position += _riding_platform.frame_delta

	# 3) 分解切向 / 法向速度
	var v_t := velocity.dot(t_dir)
	var v_n := velocity.dot(n_dir)

	var move_t := input.dot(t_dir)
	if absf(move_t) > 0.05:
		v_t = move_toward(v_t, signf(move_t) * gravity_move_speed * speed_scale, 2200.0 * delta)
	else:
		v_t = move_toward(v_t, 0.0, 2000.0 * delta)

	if gravity_grounded:
		_grav_coyote = GRAV_COYOTE
		_air_jumps_left = extra_air_jumps
	else:
		_grav_coyote = maxf(0.0, _grav_coyote - delta)

	if jump_pressed:
		_grav_buffer = GRAV_BUFFER
	elif _grav_buffer > 0.0:
		_grav_buffer = maxf(0.0, _grav_buffer - delta)

	# 起跳判定（含土狼时间、跳跃缓冲、以及可选空中二段跳）
	if _grav_buffer > 0.0:
		if gravity_grounded or _grav_coyote > 0.0:
			v_n = -gravity_jump_speed
			gravity_grounded = false
			_riding_platform = null
			_grav_coyote = 0.0
			_grav_buffer = 0.0
		elif _air_jumps_left > 0:
			v_n = -gravity_jump_speed * 0.88
			_air_jumps_left -= 1
			_grav_buffer = 0.0

	# Undertale 蓝心核心手感：松开跳跃键立刻削短上升速度（轻点低跳 45px，长按满跳 155px！）
	if not jump_held and v_n < -85.0:
		v_n = lerpf(v_n, -85.0, clampf(delta * 26.0, 0.0, 1.0))

	# 4) 施加重力加速度
	v_n = minf(v_n + gravity_accel * delta, gravity_max_fall)

	var prev_pos := global_position
	var next_pos := prev_pos + (t_dir * v_t + n_dir * v_n) * delta
	var landed := false
	var landed_plat: BattlePlatform = null

	# 5) 盒内平台单向落地碰撞（仅在沿重力方向下落 v_n >= 0 时接住）
	if v_n >= 0.0:
		var best_n := INF
		var ext_n := absf(half_extent.dot(n_dir))
		var ext_t := absf(half_extent.dot(t_dir))
		var prev_foot := prev_pos.dot(n_dir) + ext_n
		var next_foot := next_pos.dot(n_dir) + ext_n
		var next_t := next_pos.dot(t_dir)
		for p in platforms:
			if p == null or not is_instance_valid(p) or not (p is BattlePlatform):
				continue
			var bp := p as BattlePlatform
			var pr := bp.world_rect()
			# 切向投影重叠检查
			var p_center := pr.get_center()
			var p_half_t := absf((pr.size * 0.5).dot(t_dir))
			var p_half_n := absf((pr.size * 0.5).dot(n_dir))
			if absf(next_t - p_center.dot(t_dir)) > (p_half_t + ext_t - 2.0):
				continue
			# 平台朝向反重力那一侧的表面坐标
			var surface_n := p_center.dot(n_dir) - p_half_n
			if prev_foot <= surface_n + 6.0 and next_foot >= surface_n and surface_n < best_n:
				best_n = surface_n
				landed = true
				landed_plat = bp
		if landed:
			var cur_n := next_pos.dot(n_dir)
			var target_n := best_n - ext_n
			next_pos += n_dir * (target_n - cur_n)
			v_n = 0.0

	# 6) 战斗盒四壁约束（任一方向重力下，对应底壁均可稳稳落地）
	var min_x := arena_bounds.position.x + half_extent.x
	var max_x := arena_bounds.end.x - half_extent.x
	var min_y := arena_bounds.position.y + half_extent.y
	var max_y := arena_bounds.end.y - half_extent.y

	if next_pos.x < min_x:
		next_pos.x = min_x
		if n_dir == Vector2.LEFT:
			landed = true
			landed_plat = null
			v_n = 0.0
		elif n_dir == Vector2.RIGHT:
			v_n = maxf(v_n, 0.0)
		else:
			v_t = 0.0
	elif next_pos.x > max_x:
		next_pos.x = max_x
		if n_dir == Vector2.RIGHT:
			landed = true
			landed_plat = null
			v_n = 0.0
		elif n_dir == Vector2.LEFT:
			v_n = maxf(v_n, 0.0)
		else:
			v_t = 0.0

	if next_pos.y < min_y:
		next_pos.y = min_y
		if n_dir == Vector2.UP:
			landed = true
			landed_plat = null
			v_n = 0.0
		elif n_dir == Vector2.DOWN:
			v_n = maxf(v_n, 0.0)
		else:
			v_t = 0.0
	elif next_pos.y > max_y:
		next_pos.y = max_y
		if n_dir == Vector2.DOWN:
			landed = true
			landed_plat = null
			v_n = 0.0
		elif n_dir == Vector2.UP:
			v_n = maxf(v_n, 0.0)
		else:
			v_t = 0.0

	global_position = next_pos
	velocity = t_dir * v_t + n_dir * v_n
	gravity_grounded = landed
	_riding_platform = landed_plat
	if absf(move_t) > 0.05:
		facing = 1 if move_t > 0.0 else -1

func _update_trail() -> void:
	if not _has_trail_pos:
		_last_trail_pos = global_position
		_has_trail_pos = true
		return
	var moved := global_position.distance_to(_last_trail_pos)
	if moved >= 6.0:
		_trail.push_front(_last_trail_pos)
		_last_trail_pos = global_position
		while _trail.size() > 5:
			_trail.pop_back()
	elif moved < 0.5 and not _trail.is_empty():
		_trail.pop_back()

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_anim_t * 5.2)
	var alpha := 1.0
	var alert_flash := false
	if invulnerable:
		alert_flash = fmod(_blink_t, 0.14) < 0.07
		alpha = 0.96 if alert_flash else 0.34

	var base_halo := COL_GRAV_BLUE if gravity_mode else COL_ACCRETION
	var base_hi := COL_GRAV_HI if gravity_mode else COL_ACCRETION_HI
	var halo_col := COL_ALERT if alert_flash else base_halo
	var hi_col := Color.WHITE if alert_flash else base_hi

	# 1) 移动微光尾迹（让高速闪避时视线牢牢锁住奇点）
	for i in range(_trail.size()):
		var rel := _trail[i] - global_position
		var frac := 1.0 - float(i + 1) / float(_trail.size() + 1)
		draw_circle(rel, 6.0 * frac, Color(halo_col.r, halo_col.g, halo_col.b, 0.22 * frac * alpha))

	# 2) 外层引力晕（柔和品红光晕，与冷色弹幕海拉开强色相差）
	draw_circle(Vector2.ZERO, 17.5 + pulse * 1.8, Color(halo_col.r, halo_col.g, halo_col.b, 0.14 * alpha))
	draw_circle(Vector2.ZERO, 12.8 + pulse * 0.8, Color(halo_col.r, halo_col.g, halo_col.b, 0.26 * alpha))

	# 3) 章节轻量外饰（Lv0：复平面极点/奇点微十字刻度）
	if chapter_theme == "lv0":
		var tick_col := Color(hi_col.r, hi_col.g, hi_col.b, 0.58 * alpha)
		for k in range(4):
			var ang := float(k) * PI * 0.5
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(dir * 14.5, dir * 18.5, tick_col, 1.4)

	# 4) 旋转吸积双弧（引力透镜动态轮廓，静止也一眼可见）
	var spin := _anim_t * 2.8
	var arc_r := 12.2
	for s in range(2):
		var a0 := spin + float(s) * PI
		draw_arc(Vector2.ZERO, arc_r, a0, a0 + 1.15, 16, Color(halo_col.r, halo_col.g, halo_col.b, 0.88 * alpha), 2.2)
		draw_arc(Vector2.ZERO, arc_r, a0 + 0.25, a0 + 0.85, 12, Color(hi_col.r, hi_col.g, hi_col.b, 0.95 * alpha), 1.3)
		var spark_pos := Vector2(cos(a0 + 1.15), sin(a0 + 1.15)) * arc_r
		draw_circle(spark_pos, 1.7, Color(1.0, 0.92, 0.96, 0.95 * alpha))

	# 5) 视界黑洞内核（深黑实心底盘，压住背后任何亮色弹幕，保证最高对比度）
	var core_r := half_extent.x - 0.4
	draw_circle(Vector2.ZERO, core_r, Color(COL_CORE.r, COL_CORE.g, COL_CORE.b, 0.96 * alpha))

	# 6) 白炽光子环（精准贴合 half_extent 碰撞边界）
	draw_arc(Vector2.ZERO, half_extent.x + 0.8, 0.0, TAU, 28, Color(halo_col.r, halo_col.g, halo_col.b, 0.92 * alpha), 2.6)
	draw_arc(Vector2.ZERO, half_extent.x + 0.2, 0.0, TAU, 28, Color(COL_PHOTON.r, COL_PHOTON.g, COL_PHOTON.b, 0.98 * alpha), 1.4)

	# 7) 正中心奇点判定核（白炽点 + 四芒星微芒，精确标出碰撞中心）
	var star_len := 4.4 + pulse * 0.9
	var star_col := Color(COL_PHOTON.r, COL_PHOTON.g, COL_PHOTON.b, 0.95 * alpha)
	draw_line(Vector2(-star_len, 0.0), Vector2(star_len, 0.0), star_col, 1.2)
	draw_line(Vector2(0.0, -star_len), Vector2(0.0, star_len), star_col, 1.2)
	draw_circle(Vector2.ZERO, 2.3, Color(1.0, 1.0, 1.0, alpha))

	# 8) 蓝奇点重力方向小箭头（清晰标出当前有效重力指向）
	if gravity_mode:
		var gd := _cardinal_dir(gravity_dir)
		var perp := Vector2(-gd.y, gd.x)
		var tip := gd * (half_extent.x + 11.5 + pulse * 1.6)
		var base_c := gd * (half_extent.x + 5.8)
		var tri := PackedVector2Array([tip, base_c + perp * 4.5, base_c - perp * 4.5])
		draw_colored_polygon(tri, Color(hi_col.r, hi_col.g, hi_col.b, 0.92 * alpha))
