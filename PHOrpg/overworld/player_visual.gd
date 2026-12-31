class_name PlayerVisual
extends Node2D
## 大世界主角动态形象（替代原纯白矩形 Polygon2D）：
## 与战斗内「奇点 (Singularity)」视觉同源——深靛斗篷旅人剪影 + 胸口发光白炽/品红奇点核心 +
## 随移动飘动的品红围巾尾迹 + 呼吸/跑动倾斜/起跳拉伸/落地微尘粒子，侧视与 Top-Down 均适用。

const COL_CLOAK := Color("#1c243b")
const COL_CLOAK_EDGE := Color("#9db4e6")
const COL_HOOD := Color("#e8edf8")
const COL_SCARF := Color("#ff337a")
const COL_SCARF_HI := Color("#ff85b3")
const COL_CORE := Color("#fff2f8")

var _time: float = 0.0
var _facing: float = 1.0
var _was_on_floor: bool = true
var _is_td: bool = false
var _squash: Vector2 = Vector2.ONE
var _step_timer: float = 0.0
var _dust: Array = [] # [{pos: Vector2, vel: Vector2, age: float, life: float, r: float}]

func _ready() -> void:
	z_index = 8

func _process(delta: float) -> void:
	_time += delta
	var body := get_parent() as AgentBody
	var vel: Vector2 = body.velocity if body != null else Vector2.ZERO
	var on_floor: bool = body.is_on_floor if body != null else true
	var is_td: bool = false
	if body != null and body.resolver != null:
		var sample := body.resolver.sample(body.global_position)
		if sample != null:
			is_td = sample.vertical_blend > 0.5
	_is_td = is_td

	if absf(vel.x) > 12.0:
		_facing = 1.0 if vel.x > 0.0 else -1.0

	# 起跳拉伸 & 落地微压扁 + 尘土粒子
	if not is_td:
		if _was_on_floor and not on_floor and vel.y < -120.0:
			_squash = Vector2(0.80, 1.24)
			_spawn_dust(Vector2(0.0, 17.0), 5, 52.0)
			var am := get_node_or_null("/root/AudioManager")
			if am != null:
				am.call("play_sfx", "jump", -9.0)
		elif not _was_on_floor and on_floor:
			_squash = Vector2(1.22, 0.80)
			_spawn_dust(Vector2(0.0, 17.0), 6, 68.0)
			var am2 := get_node_or_null("/root/AudioManager")
			if am2 != null:
				am2.call("play_sfx", "land", -11.0)
		_was_on_floor = on_floor
	else:
		_was_on_floor = true

	_squash = _squash.lerp(Vector2.ONE, clampf(delta * 12.0, 0.0, 1.0))

	# 奔跑脚步微尘
	var speed := vel.length() if is_td else absf(vel.x)
	var foot_y := 6.0 if _is_td else 17.0
	if speed > 45.0 and (on_floor or is_td):
		_step_timer += delta
		if _step_timer >= 0.22:
			_step_timer = 0.0
			_spawn_dust(Vector2(-_facing * 4.0, foot_y), 2, 26.0)
	else:
		_step_timer = 0.14

	# 更新微尘（在局部坐标反向补偿父节点位移，留在大世界原地散开）
	var keep: Array = []
	for d in _dust:
		d["age"] = float(d["age"]) + delta
		if float(d["age"]) < float(d["life"]):
			d["pos"] = (d["pos"] as Vector2) + (d["vel"] as Vector2) * delta
			d["vel"] = (d["vel"] as Vector2) * (1.0 - clampf(delta * 4.0, 0.0, 0.9))
			keep.append(d)
	_dust = keep
	queue_redraw()

func _spawn_dust(local_foot: Vector2, count: int, spread_spd: float) -> void:
	var world_foot := global_position + local_foot
	for i in range(count):
		var ang := randf_range(-PI * 0.92, -PI * 0.08)
		_dust.append({
			"pos": world_foot + Vector2(randf_range(-5.0, 5.0), randf_range(-2.0, 1.0)),
			"vel": Vector2(cos(ang), sin(ang)) * randf_range(spread_spd * 0.4, spread_spd),
			"age": 0.0,
			"life": randf_range(0.28, 0.48),
			"r": randf_range(1.6, 3.0),
		})

func _draw() -> void:
	var body := get_parent() as AgentBody
	var vel := body.velocity if body != null else Vector2.ZERO
	var speed_x := absf(vel.x)
	var run_cycle := sin(_time * 14.0) if speed_x > 25.0 else 0.0
	var bob := sin(_time * 3.4) * 1.1 + absf(run_cycle) * -1.4
	var lean := clampf(vel.x / 260.0, -1.0, 1.0) * 0.12
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)

	# 1. 落地 / 脚步微尘（转换回当前节点局部坐标绘制）
	for d in _dust:
		var lp: Vector2 = (d["pos"] as Vector2) - global_position
		var t := clampf(float(d["age"]) / maxf(float(d["life"]), 0.01), 0.0, 1.0)
		var al := (1.0 - t) * 0.55
		draw_circle(lp, float(d["r"]) * (1.0 - t * 0.45), Color(0.88, 0.92, 0.98, al))

	# 2. 底部接地微影（Top-Down 时脚底对齐 half_extent.y=10 内侧，绝不悬出悬崖边缘！）
	var foot_y := 6.0 if _is_td else 17.0
	draw_circle(Vector2(0.0, foot_y + 0.5), 7.5, Color(0.0, 0.0, 0.0, 0.28))

	# 应用挤压拉伸与奔跑前倾
	draw_set_transform(Vector2(0.0, foot_y), lean, _squash)
	var oy := -17.0 + bob

	# 3. 飘动品红围巾尾迹（与战斗内奇点吸积盘色相呼应）
	var trail_dir := -_facing
	var wave1 := sin(_time * 7.0) * (2.5 if speed_x > 20.0 else 1.1)
	var wave2 := cos(_time * 7.0) * (3.5 if speed_x > 20.0 else 1.5)
	var scarf_pts := PackedVector2Array([
		Vector2(0.0, oy - 3.0),
		Vector2(trail_dir * (8.0 + minf(speed_x * 0.03, 5.0)), oy - 1.5 + wave1),
		Vector2(trail_dir * (14.0 + minf(speed_x * 0.04, 7.0)), oy + 1.5 + wave2),
	])
	draw_polyline(scarf_pts, COL_SCARF, 3.2, true)
	draw_polyline(scarf_pts, COL_SCARF_HI, 1.2, true)

	# 4. 迈步双脚
	var leg_l := Vector2(-3.2 + run_cycle * 3.0, oy + 15.5)
	var leg_r := Vector2(3.2 - run_cycle * 3.0, oy + 15.5)
	draw_line(Vector2(-2.5, oy + 8.0), leg_l, COL_CLOAK_EDGE, 2.2)
	draw_line(Vector2(2.5, oy + 8.0), leg_r, COL_CLOAK_EDGE, 2.2)

	# 5. 深靛斗篷身躯
	var cloak := PackedVector2Array([
		Vector2(-6.5, oy - 4.0),
		Vector2(6.5, oy - 4.0),
		Vector2(8.5, oy + 11.5),
		Vector2(-8.5, oy + 11.5),
	])
	draw_colored_polygon(cloak, COL_CLOAK)
	draw_polyline(PackedVector2Array([cloak[0], cloak[1], cloak[2], cloak[3], cloak[0]]), COL_CLOAK_EDGE, 1.4, true)

	# 6. 胸口微光奇点核（战斗形态锚点）
	draw_circle(Vector2(_facing * 1.5, oy + 2.5), 3.6 + pulse * 0.6, Color(COL_SCARF.r, COL_SCARF.g, COL_SCARF.b, 0.35))
	draw_circle(Vector2(_facing * 1.5, oy + 2.5), 2.1, COL_CORE)

	# 7. 头部兜帽剪影 + 朝向微光双眼
	draw_circle(Vector2(0.0, oy - 10.5), 6.8, COL_HOOD)
	draw_arc(Vector2(0.0, oy - 10.5), 6.8, 0.0, TAU, 20, COL_CLOAK_EDGE, 1.2)
	# 面向侧亮眼
	var ex := _facing * 2.4
	draw_circle(Vector2(ex, oy - 11.0), 1.3, Color("#151b2c"))
	draw_circle(Vector2(ex + _facing * 2.5, oy - 11.0), 1.1, Color("#151b2c"))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
