class_name BattleAvatar
extends AgentBody
## 战斗里的玩家化身：**同一个 AgentBody**，只是换成俯视移动模型 + 竞技场四壁。
##
## 复用是有意的 —— 进出战斗的移动是同一套积分器，不是两份代码。
## 视觉概念：奇点（Singularity）—— 暗黑视界内核 + 白炽光子环 + 珊瑚品红吸积双弧 + 中心判定点，
## 与弹幕（冷青/蓝白）和 # 碎片（金黄）彻底错开色相，跨全 8 关保持唯一视觉锚点，外围修饰按章节切换。

const GLYPH := "@"

const COL_CORE := Color("07030e")            ## 视界黑洞内核
const COL_PHOTON := Color("fff2f8")          ## 光子球白炽环
const COL_ACCRETION := Color("ff337a")       ## 高饱和珊瑚品红吸积盘（全游戏独占玩家色相）
const COL_ACCRETION_HI := Color("ff85b3")    ## 吸积弧高光
const COL_ALERT := Color("ff4757")           ## 受击无敌闪烁警示色

## 章节轻量外环修饰（核心奇点全游戏统一，仅外围微饰随章切换）
@export var chapter_theme: String = "lv0"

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

func _process(delta: float) -> void:
	# 轮询 + 手动边沿：注入输入不派发事件（计划坑 24）
	var input := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	integrate(delta, input)
	_anim_t += delta
	_update_trail()
	if invulnerable:
		_blink_t += delta
	elif _blink_t > 0.0:
		_blink_t = 0.0
	queue_redraw()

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

	var halo_col := COL_ALERT if alert_flash else COL_ACCRETION
	var hi_col := Color.WHITE if alert_flash else COL_ACCRETION_HI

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
