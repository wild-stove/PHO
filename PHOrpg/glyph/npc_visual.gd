class_name NpcVisual
extends Node2D
## 多层多字号 NPC 形象与 *Animation vs. Math* 风格战斗演出控制器（大地图待机 & 战斗通用）。
##
## 大地图模式 (battle_mode = false)：原地呼吸/公转待机，作为醒目的多字号符号实体。
## 战斗模式 (battle_mode = true)：NPC 形象不再是背景摆设，而是真正移动、瞄准、分裂、
##   蓄力、画几何轨迹并从自身部位发射弹幕的活体 BOSS：
##   - int_face  : 沿右侧上下巡航的巨型 ∫ 弧墙，扫荡式从脊柱推出公式波
##   - partial   : 锐角突进 + 三枚公转 ∂ 飞刃本体，从移动中的刃尖斩出链式弹幕
##   - lim       : 芝诺幽灵——直接朝玩家猛冲但在差一点碰到时急刹悬停，留残影链
##   - i         : 活体单位圆——本体沿复平面圆周旋转，实时画出半径臂 e^{iθ} 与 cosθ/sinθ 正交投影线
##   - fusion    : 阶段1 ∂突进 / 阶段2 ∫横扫 / 阶段3 物理分裂为左右反旋的 ∫ 与 ∂ 傅里叶双核 + 金色波桥
##   - matrix    : 方阵本体巡航并周期性亮起主对角线激光瞄准线，三行齐射 + 对角贯穿
##   - grad      : ∇ 尖端实时旋转指向玩家，从箭头尖端喷射梯度/拉梅曲率弹幕
##   - epsdelta  : ε 与 δ 物理分离到玩家左右两侧，交替逼近并从双子本体错拍对射
##   - contour   : ∮ 沿大椭圆闭合环路亲自巡航留下轨迹，环内点亮闪烁奇点 z₁/z₂ 爆破留数

const COL_CYAN  := Color("#5ef2e6")
const COL_GOLD  := Color("#ffcb57")
const COL_ROSE  := Color("#d484a6")
const COL_CRIM  := Color("#ff4d70")
const COL_IVORY := Color("#f2e6c9")
const COL_ICE   := Color("#8be9fd")
const COL_VIO   := Color("#c792ea")

@export var npc_id: String = "" :
	set(v):
		npc_id = v
		queue_redraw()

@export var scale_factor: float = 1.0 :
	set(v):
		scale_factor = maxf(v, 0.1)
		queue_redraw()

@export var phase_index: int = 0 :
	set(v):
		phase_index = v
		queue_redraw()

@export var animate: bool = true
@export var battle_mode: bool = false
## 大世界「已理解」和平留存态：保留原位不消失，节奏更柔和并带淡绿金光环
@export var peaceful: bool = false :
	set(v):
		peaceful = v
		queue_redraw()

var _time: float = 0.0
var _hit_flash: float = 0.0
var _ponder_pulse: float = 0.0
var _recoil: Vector2 = Vector2.ZERO

## 战斗态实时动力学状态（全部在 arena 局部/全局坐标系中）
var _arena: Rect2 = Rect2(190.0, 140.0, 900.0, 460.0)
var _avatar_pos: Vector2 = Vector2(640.0, 500.0)
var _aim_angle: float = PI
var _lim_trail: Array[Vector2] = []
var _contour_trail: Array[Vector2] = []
var _trail_timer: float = 0.0

## 分裂 / 双核位置（相对于本节点 position 的偏移）
var _sub_a_offset: Vector2 = Vector2.ZERO
var _sub_b_offset: Vector2 = Vector2.ZERO
## 实时几何辅助（单位圆半径、奇点坐标等）
var _unit_angle: float = 0.0
var _unit_radius: float = 128.0
var _poles: Array[Vector2] = []

static var _cached_font: Font = null

static func _font() -> Font:
	if _cached_font != null:
		return _cached_font
	if ResourceLoader.exists(ArtPalette.FONT_PATH):
		var f := load(ArtPalette.FONT_PATH) as Font
		if f != null:
			_cached_font = f
			return _cached_font
	_cached_font = ThemeDB.fallback_font
	return _cached_font

func trigger_hit() -> void:
	_hit_flash = 0.30
	# 受击向远离玩家方向后坐
	var away := (position - _avatar_pos)
	_recoil = away.normalized() * 18.0 if away.length_squared() > 1.0 else Vector2(0.0, -18.0)
	queue_redraw()

func trigger_ponder() -> void:
	_ponder_pulse = 0.50
	queue_redraw()

## 菜单关闭后的恢复缓冲期：弹幕与移动仍定格，但允许受击闪白/后坐/寻思波环继续播完。
func tick_feedback(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
	if _ponder_pulse > 0.0:
		_ponder_pulse = maxf(_ponder_pulse - delta, 0.0)
	_recoil = _recoil.lerp(Vector2.ZERO, clampf(delta * 10.0, 0.0, 1.0))
	queue_redraw()

func reset_anim() -> void:
	_time = 0.0
	_hit_flash = 0.0
	_ponder_pulse = 0.0
	_recoil = Vector2.ZERO
	_lim_trail.clear()
	_contour_trail.clear()
	_trail_timer = 0.0
	_sub_a_offset = Vector2.ZERO
	_sub_b_offset = Vector2.ZERO
	_unit_angle = 0.0
	_poles.clear()
	queue_redraw()

## 进入战斗时由 BattleLayer 调用，初始化各 NPC 的开局站位
func enter_battle(id: String, arena: Rect2, avatar_pos: Vector2) -> void:
	npc_id = id
	battle_mode = true
	phase_index = 0
	scale_factor = 1.0
	_arena = arena
	_avatar_pos = avatar_pos
	reset_anim()
	var c := arena.get_center()
	match npc_id:
		"int_face":
			position = Vector2(arena.end.x - 110.0, c.y)
		"matrix":
			position = Vector2(arena.end.x - 135.0, c.y - 20.0)
		"lim":
			position = Vector2(arena.end.x - 150.0, c.y - 60.0)
		"epsdelta":
			position = c + Vector2(0.0, -40.0)
			_sub_a_offset = Vector2(-260.0, 0.0)
			_sub_b_offset = Vector2(260.0, 0.0)
		"contour":
			position = c + Vector2(210.0, 0.0)
			_poles = [c + Vector2(-95.0, -25.0), c + Vector2(95.0, 25.0)]
		_:
			position = c + Vector2(0.0, -35.0)
	visible = true
	queue_redraw()

## 战斗主循环每帧推进（弹幕定格时不会被调用）
func step_battle(delta: float, arena: Rect2, avatar_pos: Vector2, p_index: int) -> void:
	if not battle_mode:
		return
	_arena = arena
	_avatar_pos = avatar_pos
	phase_index = p_index
	_time += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
	if _ponder_pulse > 0.0:
		_ponder_pulse = maxf(_ponder_pulse - delta, 0.0)
	_recoil = _recoil.lerp(Vector2.ZERO, clampf(delta * 10.0, 0.0, 1.0))

	var c := arena.get_center()
	var to_p := avatar_pos - position
	if to_p.length_squared() > 1.0:
		_aim_angle = to_p.angle()

	match npc_id:
		"int_face":
			# 沿右侧巡航的活体积分墙，像水坝一样上下扫荡
			var tx := arena.end.x - 105.0 + sin(_time * 1.4) * 28.0
			var ty := c.y + sin(_time * 1.15) * (arena.size.y * 0.30)
			position = position.lerp(Vector2(tx, ty), clampf(delta * 5.0, 0.0, 1.0))

		"partial":
			# 锐角折线巡航：每隔 2.4 秒换一个象限切角突进
			var seg := int(floor(_time / 2.4)) % 4
			var corners := [
				Vector2(c.x + 210.0, c.y - 95.0),
				Vector2(c.x - 210.0, c.y - 80.0),
				Vector2(c.x + 170.0, c.y + 75.0),
				Vector2(c.x - 170.0, c.y - 10.0),
			]
			position = position.lerp(corners[seg], clampf(delta * 4.2, 0.0, 1.0))

		"lim":
			# 芝诺逼近：朝玩家猛冲，但始终停在离玩家 115px 的渐近圈外！
			var dir := (position - avatar_pos)
			var dist := dir.length()
			var n := dir.normalized() if dist > 1.0 else Vector2.RIGHT
			var want := avatar_pos + n * 175.0 + Vector2(cos(_time * 1.9) * 38.0, sin(_time * 2.3) * 38.0)
			want.x = clampf(want.x, arena.position.x + 85.0, arena.end.x - 85.0)
			want.y = clampf(want.y, arena.position.y + 65.0, arena.end.y - 65.0)
			var rush := 6.5 if dist > 180.0 else 2.2
			position = position.lerp(want, clampf(delta * rush, 0.0, 1.0))
			_trail_timer += delta
			if _trail_timer >= 0.14:
				_trail_timer = 0.0
				_lim_trail.append(position)
				while _lim_trail.size() > 5:
					_lim_trail.pop_front()

		"i":
			# 本体就是绕单位圆旋转的复数指针 e^{iθ}，圆心稳在战场中上部
			_unit_angle += delta * 1.35
			var center_i := c + Vector2(0.0, -18.0)
			position = center_i

		"fusion":
			if phase_index == 0:
				# 阶段1：∂主导，高位锐角游走
				var tx := c.x + sin(_time * 1.6) * 230.0
				var ty := c.y - 55.0 + cos(_time * 2.1) * 55.0
				position = position.lerp(Vector2(tx, ty), clampf(delta * 4.5, 0.0, 1.0))
				_sub_a_offset = _sub_a_offset.lerp(Vector2(-14.0, -28.0), clampf(delta * 5.0, 0.0, 1.0))
				_sub_b_offset = _sub_b_offset.lerp(Vector2(16.0, 26.0), clampf(delta * 5.0, 0.0, 1.0))
			elif phase_index == 1:
				# 阶段2：∫主导，拉宽水平双翼压境
				position = position.lerp(c + Vector2(0.0, -45.0), clampf(delta * 4.0, 0.0, 1.0))
				var wing := 255.0 + sin(_time * 1.8) * 35.0
				_sub_a_offset = _sub_a_offset.lerp(Vector2(-wing, sin(_time * 1.3) * 50.0), clampf(delta * 4.0, 0.0, 1.0))
				_sub_b_offset = _sub_b_offset.lerp(Vector2(wing, -sin(_time * 1.3) * 50.0), clampf(delta * 4.0, 0.0, 1.0))
			else:
				# 阶段3：傅里叶融合终极——∫ 与 ∂ 物理分裂成左右反旋双核！
				position = position.lerp(c + Vector2(0.0, -12.0), clampf(delta * 4.0, 0.0, 1.0))
				var lx := -220.0 + cos(_time * 1.4) * 36.0
				var ly := sin(_time * 1.4) * 62.0
				var rx := 220.0 + cos(-_time * 1.4) * 36.0
				var ry := sin(-_time * 1.4) * 62.0
				_sub_a_offset = _sub_a_offset.lerp(Vector2(lx, ly), clampf(delta * 5.0, 0.0, 1.0))
				_sub_b_offset = _sub_b_offset.lerp(Vector2(rx, ry), clampf(delta * 5.0, 0.0, 1.0))

		"matrix":
			# 方阵沿右侧上下列阵巡航，每 3.5 秒横移一次压迫空间
			var tx := arena.end.x - 140.0 - absf(sin(_time * 0.55)) * 110.0
			var ty := c.y + sin(_time * 1.25) * 110.0
			position = position.lerp(Vector2(tx, ty), clampf(delta * 4.0, 0.0, 1.0))

		"grad":
			# ∇ 围绕战场中上区域滑行，尖端始终锁定玩家
			var tx := c.x + cos(_time * 1.05) * 210.0
			var ty := c.y - 45.0 + sin(_time * 1.55) * 65.0
			position = position.lerp(Vector2(tx, ty), clampf(delta * 3.8, 0.0, 1.0))

		"epsdelta":
			# ε 与 δ 分列左右两侧做对称反相正弦巡航（不再实时黏死玩家 Y 轴），形成可阅读的邻域走廊
			position = position.lerp(c + Vector2(0.0, -15.0), clampf(delta * 3.5, 0.0, 1.0))
			var wave_y := sin(_time * 1.05) * 135.0
			_sub_a_offset = _sub_a_offset.lerp(Vector2(-325.0, wave_y), clampf(delta * 3.2, 0.0, 1.0))
			_sub_b_offset = _sub_b_offset.lerp(Vector2(325.0, -wave_y), clampf(delta * 3.2, 0.0, 1.0))

		"contour":
			# ∮ 亲自沿着大椭圆闭合路径 C 巡航，身后留下发光路径
			var ang := _time * 1.15
			var rx := 270.0
			var ry := 135.0
			position = c + Vector2(cos(ang) * rx, sin(ang) * ry)
			_poles = [c + Vector2(-105.0, -18.0), c + Vector2(105.0, 18.0)]
			_trail_timer += delta
			if _trail_timer >= 0.08:
				_trail_timer = 0.0
				_contour_trail.append(position)
				while _contour_trail.size() > 22:
					_contour_trail.pop_front()

		"remainder":
			# 泰勒余项：每 2.4 秒淡出闪现到新位置
			var slot := int(floor(_time / 2.4)) % 4
			var spots := [
				c + Vector2(220.0, -90.0),
				c + Vector2(-220.0, -80.0),
				c + Vector2(200.0, 60.0),
				c + Vector2(-190.0, 50.0),
			]
			position = position.lerp(spots[slot], clampf(delta * 5.5, 0.0, 1.0))

		_:
			# 其余小怪轻量 8 字巡航
			var tx := c.x + sin(_time * 1.2) * 200.0
			var ty := c.y - 50.0 + sin(_time * 2.4) * 55.0
			position = position.lerp(Vector2(tx, ty), clampf(delta * 4.0, 0.0, 1.0))

	queue_redraw()

## 返回第 emitter_index 号弹幕发射器应锚定到的实时世界坐标！
## 让每发弹幕都真正从移动/分裂中的 NPC 部位射出。
func emitter_anchor(emitter_index: int, fallback: Vector2) -> Vector2:
	if not battle_mode:
		return fallback
	var base := position + _recoil
	match npc_id:
		"int_face":
			return base + Vector2(-18.0, 0.0)
		"partial":
			if emitter_index == 0:
				return base
			return base + Vector2(28.0, 12.0)
		"lim":
			return base
		"i":
			# 从单位圆上旋转着的 e^{iθ} 动点发射！
			return base + Vector2(cos(_unit_angle) * _unit_radius, sin(_unit_angle) * _unit_radius)
		"fusion":
			if phase_index == 0:
				return base + _sub_b_offset
			elif phase_index == 1:
				if emitter_index == 2:
					return base + _sub_a_offset
				elif emitter_index == 3:
					return base + _sub_b_offset
				return base + Vector2(0.0, -140.0)
			else:
				# Phase 3: 左核 ∫ 发 F(ω)，右核 ∂ 发 f(t)
				if emitter_index == 5:
					return base + _sub_a_offset
				return base + _sub_b_offset
		"matrix":
			if emitter_index == 0:
				return base + Vector2(-46.0, 0.0)
			elif emitter_index == 1:
				return base + Vector2(-40.0, -34.0)
			return base
		"grad":
			if emitter_index == 3:
				return fallback # 背景无伤恒等式飘字保持宽域
			return base + Vector2.from_angle(_aim_angle) * 34.0
		"epsdelta":
			return base + (_sub_a_offset if emitter_index == 0 else _sub_b_offset)
		"contour":
			if emitter_index == 0:
				return base
			# 留数爆发从环内两个奇点交替爆出！
			if not _poles.is_empty():
				var pi := int(floor(_time / 1.6)) % _poles.size()
				return _poles[pi]
			return _arena.get_center()
		"series", "diff", "remainder", "product":
			if npc_id == "remainder" and emitter_index == 1:
				return fallback
			return base
	return fallback

## 返回需要“动态瞄准玩家”的发射器的实时方向（Vector2.ZERO 表示保持 pattern 原方向）
func emitter_aim_direction(emitter_index: int) -> Vector2:
	if not battle_mode:
		return Vector2.ZERO
	var to_p := (_avatar_pos - emitter_anchor(emitter_index, position))
	var dir := to_p.normalized() if to_p.length_squared() > 4.0 else Vector2.LEFT
	match npc_id:
		"partial":
			if emitter_index == 1:
				return dir
		"lim":
			return dir
		"grad":
			if emitter_index == 2:
				return dir
		"matrix":
			if emitter_index == 1:
				return dir
		"epsdelta":
			# ε(0) 负责水平推进的清晰邻域主走廊（不瞄准）；δ(1) 负责低频异色精准探针
			if emitter_index == 1:
				return dir
		"diff", "series":
			return dir
		"remainder":
			if emitter_index == 0:
				return dir
		"product":
			# 4 臂十字弹随时间旋转扫场，彻底消除永久安全死角
			return Vector2.from_angle(_time * 0.95)
	return Vector2.ZERO

## 返回 NPC 活跃实体碰撞核（让玩家不能无脑穿模站桩；lim 永远差一点碰到所以不给接触伤害）
func hazard_points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not battle_mode or not visible or npc_id == "" or npc_id == "lim":
		return out
	var base := position + _recoil
	match npc_id:
		"i":
			var pt := base + Vector2(cos(_unit_angle) * _unit_radius, sin(_unit_angle) * _unit_radius)
			out.append({"pos": pt, "radius": 18.0})
		"fusion":
			out.append({"pos": base + _sub_a_offset, "radius": 24.0})
			out.append({"pos": base + _sub_b_offset, "radius": 24.0})
		"epsdelta":
			out.append({"pos": base + _sub_a_offset, "radius": 22.0})
			out.append({"pos": base + _sub_b_offset, "radius": 22.0})
		_:
			out.append({"pos": base, "radius": 22.0})
	return out

## 返回当前 NPC + 当前阶段的行动碎片 (#) 节拍与难度参数：
##   max_active : 场上最多同时存在的 # 数量（告别开局 4 个角落白嫖）
##   interval   : 正常发射间隔（秒）
##   first_delay: 开局第一次发射延迟（秒），先让玩家看清第一波弹幕再放出 #
##   life       : 单个 # 的有限寿命（秒），迫使玩家规划路线而不是角落蹲坑
func fragment_spec(p_index: int) -> Dictionary:
	match npc_id:
		"int_face":
			return {"max_active": 2, "interval": 2.1, "first_delay": 0.9, "life": 9.0}
		"partial":
			return {"max_active": 2, "interval": 2.3, "first_delay": 1.0, "life": 8.5}
		"lim":
			return {"max_active": 2, "interval": 2.6, "first_delay": 1.1, "life": 8.5}
		"i":
			return {"max_active": 2, "interval": 2.8, "first_delay": 1.2, "life": 7.5}
		"fusion":
			if p_index == 0:
				return {"max_active": 2, "interval": 2.4, "first_delay": 0.6, "life": 7.5}
			elif p_index == 1:
				return {"max_active": 2, "interval": 2.6, "first_delay": 0.6, "life": 7.0}
			return {"max_active": 2, "interval": 2.8, "first_delay": 0.6, "life": 6.5}
		"matrix":
			return {"max_active": 2, "interval": 2.7, "first_delay": 1.1, "life": 7.5}
		"grad":
			if p_index >= 1:
				return {"max_active": 2, "interval": 3.0, "first_delay": 1.0, "life": 6.8}
			return {"max_active": 2, "interval": 2.6, "first_delay": 1.1, "life": 7.5}
		"epsdelta":
			return {"max_active": 2, "interval": 2.8, "first_delay": 1.1, "life": 7.2}
		"contour":
			return {"max_active": 2, "interval": 3.0, "first_delay": 1.2, "life": 7.5}
		"fake_a":
			return {"max_active": 2, "interval": 0.9, "first_delay": 0.25, "life": 12.0}
		_:
			return {"max_active": 2, "interval": 2.2, "first_delay": 0.9, "life": 8.5}

func _clamp_arena(pt: Vector2, arena: Rect2, pad: float = 48.0) -> Vector2:
	return Vector2(
		clampf(pt.x, arena.position.x + pad, arena.end.x - pad),
		clampf(pt.y, arena.position.y + pad, arena.end.y - pad)
	)

## 按当前 NPC 本体位置、弹幕形态与战斗阶段，生成一枚有明确空间语义的行动碎片 (#)。
func spawn_fragment(next_index: int, arena: Rect2, avatar_pos: Vector2, p_index: int, seq: int) -> ActionFragment:
	var spec := fragment_spec(p_index)
	var life: float = float(spec["life"])
	var c := arena.get_center()
	var base := position + _recoil
	var f := ActionFragment.new(next_index, c, "#")
	f.max_life = life
	var sign_alt := 1.0 if (seq % 2 == 0) else -1.0

	match npc_id:
		"int_face":
			# 随 ∫ 弧墙向左推出并减速悬停在战场中左段（行程 ~440px，覆盖全场而不是卡在右半边）
			f.pos = _clamp_arena(base + Vector2(-28.0, sign_alt * 36.0), arena)
			f.mode = ActionFragment.Mode.SLIDE_DAMPED
			f.vel = Vector2(-420.0, sign_alt * 55.0)
			f.drag = 0.95

		"partial":
			# 从 ∂ 突进的相反侧安全尾迹弹出，鼓励玩家绕背抓切口
			var away := (c - base)
			var dir := away.normalized() if away.length_squared() > 4.0 else Vector2.LEFT
			f.pos = _clamp_arena(base - dir * 24.0, arena)
			f.mode = ActionFragment.Mode.SLIDE_DAMPED
			f.vel = dir.rotated(sign_alt * 0.45) * 230.0
			f.drag = 1.45

		"lim":
			# 芝诺逃逸碎片：从 lim 悬停点滑出，玩家靠近时短暂退缩但逃逸能量衰减
			var side := Vector2.from_angle(_aim_angle + sign_alt * 0.85)
			f.pos = _clamp_arena(base + side * 24.0, arena)
			f.mode = ActionFragment.Mode.EVADE_DAMPED
			f.vel = side * 190.0
			f.drag = 1.6
			f.evade_energy = 0.95

		"i":
			# 单位圆共轭点：绕单位圆运行在 i 动点对侧 (差 π 或 π/2)
			var conj_ang := _unit_angle + (PI if seq % 2 == 0 else PI * 0.65)
			f.home = base
			f.orbit_r = _unit_radius * 0.92
			f.phase = conj_ang
			f.spin = 0.95
			f.mode = ActionFragment.Mode.ORBIT
			f.pos = _clamp_arena(f.home + Vector2(cos(f.phase), sin(f.phase)) * f.orbit_r, arena)

		"fusion":
			if p_index == 0:
				# 阶段1 (∂主导)：从 ∂ 核斜切反侧甩出
				var pb := base + _sub_b_offset
				var dir := (c - pb).normalized() if pb.distance_to(c) > 4.0 else Vector2.DOWN
				f.pos = _clamp_arena(pb, arena)
				f.mode = ActionFragment.Mode.SLIDE_DAMPED
				f.vel = dir.rotated(sign_alt * 0.5) * 240.0
				f.drag = 1.5
			elif p_index == 1:
				# 阶段2 (∫主导)：从左/右 ∫ 翼向中心汇流通道滑入
				var wing := base + (_sub_a_offset if seq % 2 == 0 else _sub_b_offset)
				var inward := Vector2(1.0 if seq % 2 == 0 else -1.0, sign_alt * 0.28).normalized()
				f.pos = _clamp_arena(wing, arena)
				f.mode = ActionFragment.Mode.SLIDE_DAMPED
				f.vel = inward * 245.0
				f.drag = 1.15
			else:
				# 阶段3 (傅里叶双涡)：直接生成在金色傅里叶波桥上，于双涡之间的静眼摆动！
				var pa := base + _sub_a_offset
				var pb := base + _sub_b_offset
				f.home = _clamp_arena(pa.lerp(pb, 0.28), arena)
				f.target = _clamp_arena(pa.lerp(pb, 0.72), arena)
				f.orbit_r = 26.0
				f.phase = 0.0 if seq % 2 == 0 else PI
				f.spin = 1.45
				f.mode = ActionFragment.Mode.WAVE_BRIDGE
				f.pos = f.home.lerp(f.target, 0.5)

		"matrix":
			# 正交基网格滑行：严格沿水平或垂直方向匀速穿行，与主对角线激光正交
			f.pos = _clamp_arena(base + Vector2(-56.0, sign_alt * 48.0), arena)
			f.mode = ActionFragment.Mode.DRIFT
			if seq % 2 == 0:
				f.vel = Vector2(-78.0, 0.0)
			else:
				f.vel = Vector2(0.0, sign_alt * 72.0)

		"grad":
			# 垂直于瞄准射线两侧弹出（鼓励侧移躲避）；阶段2带轻微旋度公转
			var perp := Vector2.from_angle(_aim_angle + sign_alt * PI * 0.5)
			f.pos = _clamp_arena(base + perp * 32.0, arena)
			if p_index >= 1:
				f.home = _clamp_arena(base + perp * 110.0, arena)
				f.orbit_r = 42.0
				f.phase = _aim_angle
				f.spin = 1.35 * sign_alt
				f.mode = ActionFragment.Mode.ORBIT
				f.pos = f.home + Vector2(cos(f.phase), sin(f.phase)) * f.orbit_r
			else:
				f.mode = ActionFragment.Mode.SLIDE_DAMPED
				f.vel = perp * 220.0
				f.drag = 1.4

		"epsdelta":
			# 交替从 ε (左) / δ (右) 射向中轴博弈带，引导玩家在左右错拍缝隙中抢点
			var from_left := (seq % 2 == 0)
			var src := base + (_sub_a_offset if from_left else _sub_b_offset)
			f.pos = _clamp_arena(src + Vector2(28.0 if from_left else -28.0, 0.0), arena)
			f.mode = ActionFragment.Mode.SLIDE_DAMPED
			f.vel = Vector2(260.0 if from_left else -260.0, sign_alt * 35.0)
			f.drag = 1.1

		"contour":
			# 奇点诱饵：在 ∮ 闭合椭圆环内部两个奇点 z₁/z₂ 之间穿梭，必须切入环内拾取
			var p0: Vector2 = _poles[0] if _poles.size() >= 1 else c + Vector2(-95.0, -18.0)
			var p1: Vector2 = _poles[1] if _poles.size() >= 2 else c + Vector2(95.0, 18.0)
			f.home = _clamp_arena(p0, arena)
			f.target = _clamp_arena(p1, arena)
			f.orbit_r = 22.0
			f.phase = 0.0 if seq % 2 == 0 else PI
			f.spin = 1.25
			f.mode = ActionFragment.Mode.WAVE_BRIDGE
			f.pos = f.home.lerp(f.target, 0.5)

		_:
			# 4 种小怪：从移动本体缓速滑出（余项留在闪现原位附近）
			var dir := (c - base).normalized() if base.distance_to(c) > 8.0 else Vector2.LEFT
			f.pos = _clamp_arena(base, arena)
			f.mode = ActionFragment.Mode.SLIDE_DAMPED
			f.vel = dir.rotated(sign_alt * 0.6) * (60.0 if npc_id == "remainder" else 170.0)
			f.drag = 1.4

	# 公平兜底：绝不直接刷在玩家脚下（防止无意识误触立刻弹菜单）
	if avatar_pos != Vector2.ZERO and f.pos.distance_to(avatar_pos) < 95.0:
		var push := (f.pos - avatar_pos)
		var pn := push.normalized() if push.length_squared() > 1.0 else Vector2.UP
		f.pos = _clamp_arena(avatar_pos + pn * 115.0, arena)
	return f

# ---------------------------------------------------------------- 绘制

func _process(delta: float) -> void:
	if not animate or battle_mode:
		# 战斗模式下由 BattleLayer.step_battle() 统一驱动（定格时自然停住）
		return
	_time += delta * (0.58 if peaceful else 1.0)
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
	if _ponder_pulse > 0.0:
		_ponder_pulse = maxf(_ponder_pulse - delta, 0.0)
	queue_redraw()

func _a(c: Color, alpha: float) -> Color:
	var out := Color(c.r, c.g, c.b, clampf(alpha, 0.0, 1.0))
	if _hit_flash > 0.0:
		var t := clampf(_hit_flash / 0.30, 0.0, 1.0)
		out = out.lerp(Color(1.0, 1.0, 1.0, out.a), t * 0.75)
	elif _ponder_pulse > 0.0:
		var t := clampf(_ponder_pulse / 0.50, 0.0, 1.0)
		out = out.lerp(Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, out.a), t * 0.38)
	return out

func _sz(base: int) -> int:
	return maxi(8, int(round(float(base) * scale_factor)))

func _p(x: float, y: float) -> Vector2:
	var shake := Vector2.ZERO
	if _hit_flash > 0.0:
		shake = Vector2(sin(_time * 75.0) * 6.0 * (_hit_flash / 0.30), 0.0)
	return Vector2(x * scale_factor, y * scale_factor) + _recoil + shake

func _draw_str_c(pos: Vector2, text: String, fsize: int, col: Color) -> void:
	var f := _font()
	var s := _sz(fsize)
	var m := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s)
	var draw_pos := Vector2(pos.x - m.x * 0.5, pos.y + float(s) * 0.34)
	draw_string(f, draw_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

func _draw_sub(pos: Vector2, base: String, sub: String, fsize: int, col: Color, sub_col: Color) -> void:
	var f := _font()
	var s := _sz(fsize)
	var ss := maxi(8, int(round(float(s) * 0.56)))
	var bw := f.get_string_size(base, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
	var total := bw + sw
	var x0 := pos.x - total * 0.5
	draw_string(f, Vector2(x0, pos.y + float(s) * 0.34), base, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)
	draw_string(f, Vector2(x0 + bw, pos.y + float(s) * 0.34 + float(s) * 0.24), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, sub_col)

func _draw_sup(pos: Vector2, base: String, sup: String, fsize: int, col: Color, sup_col: Color) -> void:
	var f := _font()
	var s := _sz(fsize)
	var ss := maxi(8, int(round(float(s) * 0.56)))
	var bw := f.get_string_size(base, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var sw := f.get_string_size(sup, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
	var total := bw + sw
	var x0 := pos.x - total * 0.5
	draw_string(f, Vector2(x0, pos.y + float(s) * 0.34), base, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)
	draw_string(f, Vector2(x0 + bw, pos.y + float(s) * 0.34 - float(s) * 0.34), sup, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, sup_col)

func _draw_ring(rx: float, ry: float, items: Array, fsize: int, col: Color, angle_offset: float) -> void:
	var n := items.size()
	for i in range(n):
		var ang := angle_offset + TAU * float(i) / float(n)
		_draw_str_c(_p(cos(ang) * rx, sin(ang) * ry), String(items[i]), fsize, col)

func _draw() -> void:
	if npc_id == "":
		return
	var bob := sin(_time * 2.1) * (3.0 if battle_mode else 4.5)
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)

	# 寻思成功时的金色共鸣波环
	if _ponder_pulse > 0.0:
		var pt := 1.0 - _ponder_pulse / 0.50
		draw_arc(_recoil, (36.0 + pt * 72.0) * scale_factor, 0.0, TAU, 36, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, (1.0 - pt) * 0.75), 2.0)

	# 大世界已理解留存的温和光环（实际位置不变，标示和平态）
	if peaceful and not battle_mode:
		var peace_r := (56.0 + 4.0 * pulse) * scale_factor
		draw_arc(Vector2.ZERO, peace_r, 0.0, TAU, 36, Color(0.30, 0.94, 0.48, 0.24 + 0.14 * pulse), 1.8)
		draw_arc(Vector2.ZERO, peace_r + 6.0 * scale_factor, 0.0, TAU, 36, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.14 + 0.08 * pulse), 1.0)

	match npc_id:
		"sigma":
			_draw_sub(_p(-74.0, -22.0 + bob * 0.6), "a", "1", 15, _a(COL_GOLD, 0.52), _a(COL_GOLD, 0.52))
			_draw_str_c(_p(-64.0, 16.0 - bob * 0.4), "+", 15, _a(COL_GOLD, 0.45))
			_draw_sub(_p(74.0, -22.0 - bob * 0.6), "a", "2", 15, _a(COL_GOLD, 0.52), _a(COL_GOLD, 0.52))
			_draw_str_c(_p(68.0, 16.0 + bob * 0.4), "+", 15, _a(COL_GOLD, 0.45))
			_draw_sub(_p(88.0, 16.0 + bob * 0.5), "a", "3", 13, _a(COL_GOLD, 0.35), _a(COL_GOLD, 0.35))
			_draw_str_c(_p(0.0, -2.0 + bob), "Σ", 98, _a(COL_GOLD, 0.16 + 0.08 * pulse))
			_draw_str_c(_p(0.0, bob), "Σ", 76, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(0.0, -52.0 + bob * 0.8), "∞", 24, _a(COL_IVORY, 0.95))
			_draw_str_c(_p(0.0, 52.0 + bob * 0.8), "n=1", 18, _a(COL_IVORY, 0.90))

		"fruit":
			# 树冠顶端的符号果实：金色内核 + 交织缠绕的 ∫ / ∂ / dx / ∮ 壳层
			draw_arc(_p(0.0, bob), (36.0 + 4.0 * pulse) * scale_factor, 0.0, TAU, 36, _a(COL_GOLD, 0.32 + 0.18 * pulse), 2.0)
			draw_arc(_p(0.0, bob), 24.0 * scale_factor, 0.0, TAU, 28, _a(COL_CYAN, 0.45), 1.5)
			_draw_ring(38.0, 32.0, ["∫", "∂", "dx", "∮", "Σ", "dy"], 16, _a(COL_CYAN, 0.82), _time * 0.85)
			_draw_ring(22.0, 20.0, ["f", "x", "d", "t"], 13, _a(COL_IVORY, 0.72), -_time * 1.25)
			_draw_str_c(_p(0.0, bob), "◉", 46, _a(COL_GOLD, 0.25 + 0.15 * pulse))
			_draw_str_c(_p(0.0, bob), "★", 34, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(0.0, -44.0 + bob * 0.5), "│", 18, _a(COL_GOLD, 0.65))

		"int_face":
			var sway := sin(_time * 2.2) * 5.0
			if battle_mode:
				# 上下积分限夹轨线
				draw_line(_p(-58.0, -48.0), _p(36.0, -48.0), _a(COL_GOLD, 0.35), 1.5)
				draw_line(_p(-58.0, 48.0), _p(36.0, 48.0), _a(COL_GOLD, 0.35), 1.5)
			_draw_str_c(_p(-22.0 - sway, bob), "∫", 112, _a(COL_CYAN, 0.18))
			_draw_str_c(_p(-10.0 - sway * 0.5, bob), "∫", 96, _a(COL_CYAN, 0.42))
			_draw_str_c(_p(0.0, bob), "∫", 88, _a(COL_CYAN, 1.0))
			_draw_str_c(_p(24.0, -42.0 + bob), "b", 24, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(-22.0, 44.0 + bob), "a", 24, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(48.0, -4.0 + bob * 0.6), "f(x)", 20, _a(COL_IVORY, 0.88))
			_draw_str_c(_p(56.0, 20.0 + sin(_time * 2.6) * 5.0), "dx", 16, _a(COL_CYAN, 0.78))

		"partial":
			if battle_mode:
				# 链式法则三角连线，连接三枚公转飞刃
				var pts: Array[Vector2] = []
				for i in range(3):
					var ang := -PI * 0.5 + _time * 1.45 + TAU * float(i) / 3.0
					pts.append(_p(cos(ang) * 76.0, sin(ang) * 58.0))
				for i in range(3):
					draw_line(pts[i], pts[(i + 1) % 3], _a(COL_CRIM, 0.32), 1.5)
			_draw_ring(76.0, 58.0, ["∂f", "∂x", "∂y"], 17, _a(COL_CRIM, 0.85), -PI * 0.5 + _time * (1.45 if battle_mode else 0.85))
			var jitter := sin(_time * 6.0) * 2.5
			_draw_str_c(_p(14.0 + jitter, -6.0 + bob), "∂", 86, _a(COL_CRIM, 0.25))
			_draw_str_c(_p(-8.0 - jitter, 4.0 + bob), "∂", 86, _a(COL_ROSE, 0.42))
			_draw_str_c(_p(0.0, -2.0 + bob), "∂", 82, _a(COL_CRIM, 1.0))
			_draw_str_c(_p(38.0, 12.0 + bob * 0.7), "/", 40, _a(COL_IVORY, 0.82))
			_draw_str_c(_p(-52.0, -36.0 - bob * 0.5), "-1", 17, _a(COL_GOLD, 0.82))

		"teach_int_delta":
			var shift := sin(_time * 2.2) * 5.0
			_draw_str_c(_p(-48.0 + shift, bob), "∫", 74, _a(COL_CYAN, 0.95))
			_draw_str_c(_p(48.0 - shift, -bob), "∂", 72, _a(COL_CRIM, 0.95))
			_draw_str_c(_p(0.0, 0.0), "⇄", 26, _a(COL_GOLD, 0.88))
			_draw_str_c(_p(-48.0, 44.0), "dx", 16, _a(COL_CYAN, 0.75))
			_draw_str_c(_p(48.0, 44.0), "d/dx", 16, _a(COL_CRIM, 0.75))

		"lim":
			if battle_mode:
				# 芝诺真实移动残影链 + 渐近虚线指向玩家
				for i in range(_lim_trail.size()):
					var t_off := _lim_trail[i] - position
					var al := float(i + 1) / float(_lim_trail.size() + 1) * 0.36
					_draw_str_c(t_off, "lim", 36 + i * 4, _a(COL_ICE, al))
				var to_p := _avatar_pos - position
				if to_p.length() > 30.0:
					draw_line(_recoil, to_p * 0.72, _a(COL_ICE, 0.22), 1.5)
				_draw_str_c(_p(0.0, bob), "lim", 58, _a(COL_ICE, 1.0))
				_draw_str_c(_p(0.0, 40.0), "x → a", 20, _a(COL_IVORY, 0.92))
				_draw_str_c(_p(58.0, -28.0), "f'/g'", 15, _a(COL_GOLD, 0.78))
			else:
				# 大世界紧凑芝诺逼近动画：在原位 [-14, +24] 局部范围内急进急刹、留残影，永远差一步触及虚线
				var cyc := fmod(_time * 0.42, 1.0)
				var z_pos := (1.0 - exp(-4.8 * cyc)) * 28.0 - 10.0 if cyc < 0.78 else lerpf(18.0, -10.0, (cyc - 0.78) / 0.22)
				draw_line(_p(28.0, -34.0), _p(28.0, 34.0), _a(COL_ICE, 0.24), 1.2)
				for ti in range(3):
					var lag := float(3 - ti) * 0.09
					var tc := maxf(cyc - lag, 0.0)
					var tx := (1.0 - exp(-4.8 * tc)) * 28.0 - 10.0 if tc < 0.78 else lerpf(18.0, -10.0, (tc - 0.78) / 0.22)
					_draw_str_c(_p(tx, bob * 0.7), "lim", 40 + ti * 5, _a(COL_ICE, 0.14 + float(ti) * 0.14))
				_draw_str_c(_p(z_pos, bob), "lim", 58, _a(COL_ICE, 1.0))
				_draw_str_c(_p(z_pos * 0.4, 40.0), "x → a", 20, _a(COL_IVORY, 0.92))
				_draw_str_c(_p(56.0, -28.0), "f'/g'", 15, _a(COL_GOLD, 0.78))

		"i":
			if battle_mode:
				# Animation vs. Math 核心复平面单位圆演出！
				var r := _unit_radius
				var pt := Vector2(cos(_unit_angle) * r, sin(_unit_angle) * r)
				# 实轴 & 虚轴十字标尺
				draw_line(Vector2(-r - 28.0, 0.0), Vector2(r + 28.0, 0.0), _a(COL_IVORY, 0.18), 1.0)
				draw_line(Vector2(0.0, -r - 24.0), Vector2(0.0, r + 24.0), _a(COL_IVORY, 0.18), 1.0)
				# 单位圆轨道
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, _a(COL_VIO, 0.42), 2.0)
				# 旋转半径臂 e^{iθ} + cosθ / isinθ 正交投影直角边
				draw_line(Vector2.ZERO, pt, _a(COL_GOLD, 0.78), 2.0)
				draw_line(Vector2.ZERO, Vector2(pt.x, 0.0), _a(COL_CYAN, 0.55), 2.0)
				draw_line(Vector2(pt.x, 0.0), pt, _a(COL_ROSE, 0.55), 2.0)
				_draw_str_c(Vector2(r + 16.0, 0.0), "1", 14, _a(COL_CYAN, 0.75))
				_draw_str_c(Vector2(-r - 18.0, 0.0), "-1", 14, _a(COL_CYAN, 0.75))
				_draw_str_c(Vector2(0.0, -r - 14.0), "i", 15, _a(COL_CYAN, 0.82))
				_draw_str_c(Vector2(0.0, r + 14.0), "-i", 14, _a(COL_CYAN, 0.75))
				_draw_str_c(Vector2(pt.x * 0.5, 14.0), "cosθ", 13, _a(COL_CYAN, 0.85))
				_draw_str_c(Vector2(pt.x + 24.0, pt.y * 0.5), "isinθ", 13, _a(COL_ROSE, 0.85))
				# 活体 i 站在旋转动点上！
				_draw_str_c(pt + Vector2(0.0, 4.0), "i", 68, _a(COL_VIO, 1.0))
				_draw_str_c(pt + Vector2(1.0, -28.0), "◆", 16, _a(COL_CYAN, 1.0))
				_draw_sup(pt + Vector2(36.0, -24.0), "e", "-iθ", 15, _a(COL_GOLD, 0.95), _a(COL_GOLD, 0.95))
			else:
				# 大世界紧凑螺旋旋绕动画：在原位半径 ~24px 内沿呼吸螺旋旋转并留 4 枚残影
				var ang := _time * 1.45
				var rad_x := 22.0 + sin(_time * 0.9) * 5.0
				var rad_y := 16.0 + cos(_time * 0.9) * 4.0
				draw_arc(Vector2.ZERO, 24.0 * scale_factor, 0.0, TAU, 32, _a(COL_VIO, 0.24), 1.4)
				_draw_ring(76.0, 58.0, ["1", "i", "-1", "-i"], 15, _a(COL_CYAN, 0.70), _time * 0.65)
				_draw_sup(_p(60.0, 40.0 + bob * 0.5), "e", "-iθ", 16, _a(COL_GOLD, 0.90), _a(COL_GOLD, 0.90))
				for gi in range(4):
					var ga := ang - float(4 - gi) * 0.42
					var gx := cos(ga) * rad_x
					var gy := sin(ga) * rad_y
					var al := 0.12 + float(gi) * 0.11
					_draw_str_c(_p(gx, gy + 6.0), "i", 66 + gi * 3, _a(COL_VIO, al))
				var ix := cos(ang) * rad_x
				var iy := sin(ang) * rad_y
				_draw_str_c(_p(ix, iy + 6.0), "i", 80, _a(COL_VIO, 1.0))
				_draw_str_c(_p(ix + 1.0, iy - 32.0), "◆", 17, _a(COL_CYAN, 0.90 + 0.10 * pulse))

		"fusion":
			var int_a := 1.0 if phase_index != 0 else 0.52
			var par_a := 1.0 if phase_index != 1 else 0.52
			var fourier_a := 0.95 if phase_index >= 2 else 0.45
			var pa := _sub_a_offset + _recoil if battle_mode else _p(-14.0, -28.0 + bob)
			var pb := _sub_b_offset + _recoil if battle_mode else _p(16.0, 26.0 - bob)
			if battle_mode:
				# 连接 ∫ 与 ∂ 双核的动态金色傅里叶波桥！
				var segs := 18
				var prev := pa
				for si in range(1, segs + 1):
					var t := float(si) / float(segs)
					var mid := pa.lerp(pb, t)
					var amp := (18.0 if phase_index >= 2 else 6.0) * sin(t * PI)
					var wave := sin(t * TAU * 2.5 - _time * 6.0) * amp
					var perp := (pb - pa).orthogonal().normalized() if pa.distance_to(pb) > 2.0 else Vector2.UP
					var cur := mid + perp * wave
					draw_line(prev, cur, _a(COL_GOLD, 0.65 if phase_index >= 2 else 0.42), 2.0)
					prev = cur
			else:
				_draw_str_c(_p(0.0, 0.0), "──────", 22, _a(COL_GOLD, 0.85 + 0.15 * pulse))
			_draw_str_c(pa + Vector2(-8.0, 0.0), "∫", 84, _a(COL_CYAN, 0.26 * int_a))
			_draw_str_c(pa, "∫", 74, _a(COL_CYAN, int_a))
			_draw_str_c(pa + Vector2(34.0, -18.0), "dx", 18, _a(COL_CYAN, 0.90 * int_a))
			_draw_str_c(pb + Vector2(8.0, 0.0), "∂", 80, _a(COL_CRIM, 0.26 * par_a))
			_draw_str_c(pb, "∂", 72, _a(COL_CRIM, par_a))
			_draw_str_c(pb + Vector2(-36.0, 18.0), "dt", 18, _a(COL_CRIM, 0.90 * par_a))
			if phase_index >= 2 or not battle_mode:
				var spin := _time * (1.4 if phase_index >= 2 else 0.45)
				_draw_str_c(pa + Vector2(cos(spin) * 58.0, sin(spin) * 44.0), "F(ω)", 14, _a(COL_CYAN, fourier_a))
				_draw_str_c(pb + Vector2(cos(-spin) * 58.0, sin(-spin) * 44.0), "f(t)", 14, _a(COL_CRIM, fourier_a))

		"matrix":
			var breath := sin(_time * 2.4) * 3.0
			if battle_mode:
				# 对角化亮线 + 瞄准激光提示
				draw_line(_p(-36.0, -30.0), _p(36.0, 30.0), _a(COL_GOLD, 0.25 + 0.35 * pulse), 2.0)
			_draw_str_c(_p(-54.0 - breath, bob), "[", 92, _a(COL_IVORY, 0.95))
			_draw_str_c(_p(54.0 + breath, bob), "]", 92, _a(COL_IVORY, 0.95))
			var rows := [["1", "0", "0"], ["0", "λ", "0"], ["0", "0", "1"]]
			for r in range(3):
				for c in range(3):
					var is_diag := r == c
					var col := _a(COL_GOLD, 0.85 + 0.15 * pulse) if is_diag else _a(COL_IVORY, 0.55)
					_draw_str_c(_p(float(c - 1) * 28.0, float(r - 1) * 24.0 + bob), rows[r][c], 22, col)
			_draw_sup(_p(-82.0, -32.0 + bob * 0.6), "P", "-1", 16, _a(COL_CYAN, 0.78), _a(COL_CYAN, 0.78))
			_draw_str_c(_p(80.0, -32.0 + bob * 0.6), "P", 16, _a(COL_CYAN, 0.78))
			_draw_sub(_p(-28.0, 56.0), "δ", "ij", 15, _a(COL_ROSE, 0.78), _a(COL_ROSE, 0.78))
			_draw_sub(_p(28.0, 56.0), "ε", "ijk", 15, _a(COL_ROSE, 0.78), _a(COL_ROSE, 0.78))

		"grad":
			if battle_mode:
				# 梯度瞄准射线指向玩家！
				var aim_v := Vector2.from_angle(_aim_angle)
				draw_line(_recoil, _recoil + aim_v * 115.0, _a(COL_GOLD, 0.35 + 0.25 * pulse), 2.0)
				_draw_str_c(_recoil + aim_v * 124.0, "→", 16, _a(COL_GOLD, 0.80))
			var r_exp := 1.0 + 0.10 * sin(_time * 3.2)
			_draw_ring(76.0 * r_exp, 48.0 * r_exp, ["→", "↗", "↑", "↖", "←", "↙", "↓", "↘"], 15, _a(COL_GOLD, 0.48), 0.0)
			_draw_str_c(_p(0.0, -6.0 + bob), "∇", 96, _a(COL_GOLD, 0.22))
			_draw_str_c(_p(0.0, -8.0 + bob), "∇", 78, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(0.0, -16.0 + bob), "∇", 36, _a(COL_IVORY, 0.80))
			var lame_a := 1.0 if phase_index >= 1 else 0.72
			_draw_sub(_p(-34.0, 58.0), "h", "1", 16, _a(COL_CYAN, lame_a), _a(COL_CYAN, lame_a))
			_draw_sub(_p(0.0, 58.0), "h", "2", 16, _a(COL_CYAN, lame_a), _a(COL_CYAN, lame_a))
			_draw_sub(_p(34.0, 58.0), "h", "3", 16, _a(COL_CYAN, lame_a), _a(COL_CYAN, lame_a))

		"epsdelta":
			var pe := _sub_a_offset + _recoil if battle_mode else _p(-22.0, -2.0 + sin(_time * 2.8) * 5.0)
			var pd := _sub_b_offset + _recoil if battle_mode else _p(24.0, 2.0 - sin(_time * 2.8) * 5.0)
			if battle_mode:
				# 画出 ε 与 δ 的左右邻域界线
				draw_line(pe + Vector2(26.0, -56.0), pe + Vector2(26.0, 56.0), _a(COL_CYAN, 0.35), 1.5)
				draw_line(pd + Vector2(-26.0, -40.0), pd + Vector2(-26.0, 40.0), _a(COL_ROSE, 0.35), 1.5)
			_draw_str_c(pe + Vector2(-34.0, 0.0), "(", 74, _a(COL_CYAN, 0.35))
			_draw_str_c(pe, "ε", 68, _a(COL_CYAN, 1.0))
			_draw_str_c(pe + Vector2(0.0, -44.0), "∀", 20, _a(COL_IVORY, 0.92))
			_draw_str_c(pd + Vector2(34.0, 0.0), ")", 74, _a(COL_ROSE, 0.35))
			_draw_str_c(pd, "δ", 68, _a(COL_ROSE, 1.0))
			_draw_str_c(pd + Vector2(0.0, -44.0), "∃", 20, _a(COL_IVORY, 0.92))

		"contour":
			if battle_mode:
				# 画出 ∮ 亲自巡航留下的发光闭合轨迹 + 环内闪烁奇点 z1, z2！
				for i in range(1, _contour_trail.size()):
					var al := float(i) / float(_contour_trail.size()) * 0.55
					draw_line(_contour_trail[i - 1] - position, _contour_trail[i] - position, _a(COL_CYAN, al), 2.5)
				for pi in range(_poles.size()):
					var lp := _poles[pi] - position
					var p_rad := 10.0 + 6.0 * sin(_time * 5.0 + float(pi) * PI)
					draw_arc(lp, p_rad, 0.0, TAU, 24, _a(COL_GOLD, 0.72), 1.5)
					_draw_sub(lp + Vector2(0.0, -18.0), "z", str(pi + 1), 15, _a(COL_GOLD, 0.92), _a(COL_GOLD, 0.92))
				_draw_str_c(_p(0.0, bob), "∮", 100, _a(COL_CYAN, 0.22))
				_draw_str_c(_p(0.0, bob), "∮", 84, _a(COL_CYAN, 1.0))
				_draw_str_c(_p(28.0, 42.0), "C", 20, _a(COL_GOLD, 0.95))
			else:
				# 大世界紧凑闭合环路微巡航（±18px 内）+ 环内闪动奇点
				var ca := _time * 1.15
				var cx := cos(ca) * 18.0
				var cy := sin(ca) * 11.0
				draw_arc(Vector2.ZERO, 22.0 * scale_factor, 0.0, TAU, 28, _a(COL_CYAN, 0.22), 1.3)
				draw_circle(Vector2.ZERO, (3.0 + 1.5 * pulse) * scale_factor, _a(COL_GOLD, 0.78))
				_draw_str_c(_p(cx, cy), "∮", 96, _a(COL_CYAN, 0.22))
				_draw_str_c(_p(cx, cy), "∮", 82, _a(COL_CYAN, 1.0))
				_draw_str_c(_p(cx + 26.0, cy + 38.0), "C", 19, _a(COL_GOLD, 0.95))

		"series":
			_draw_str_c(_p(-26.0, bob), "Σ", 56, _a(COL_IVORY, 1.0))
			_draw_sub(_p(18.0, 4.0 + bob), "a", "n", 28, _a(COL_GOLD, 1.0), _a(COL_GOLD, 1.0))
			_draw_str_c(_p(-26.0, -38.0 + bob), "∞", 16, _a(COL_CYAN, 0.80))

		"diff":
			_draw_str_c(_p(-28.0, bob), "dy", 36, _a(COL_ROSE, 1.0))
			_draw_str_c(_p(6.0, bob), "=", 26, _a(COL_IVORY, 0.72))
			_draw_str_c(_p(40.0, -10.0 + bob * 0.8), "f'(x)", 20, _a(COL_IVORY, 0.95))
			_draw_str_c(_p(44.0, 16.0 + bob * 1.1), "dx", 26, _a(COL_CRIM, 1.0))

		"remainder":
			var ghost := 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 2.8))
			_draw_str_c(_p(-18.0, -6.0 + bob), "R", 64, _a(COL_ICE, 0.28 * ghost))
			_draw_sub(_p(4.0, bob), "R", "n", 56, _a(COL_ICE, ghost), _a(COL_GOLD, ghost))
			_draw_sup(_p(0.0, 44.0), "o((x-a)", "n)", 14, _a(COL_ICE, 0.70), _a(COL_ICE, 0.70))

		"product":
			_draw_str_c(_p(-18.0, bob), "∏", 62, _a(COL_GOLD, 1.0))
			_draw_sub(_p(30.0, 6.0 + bob), "a", "k", 26, _a(COL_IVORY, 1.0), _a(COL_GOLD, 1.0))
			_draw_str_c(_p(-18.0, -40.0 + bob), "n", 16, _a(COL_GOLD, 0.78))
			_draw_str_c(_p(-18.0, 42.0 + bob), "k=1", 14, _a(COL_IVORY, 0.72))

		# ---- 第 1 关《惯性牢笼》全 16 名 NPC 符号形象 ----
		"forced_osc":
			var sw := sin(_time * 3.4) * 14.0
			_draw_str_c(_p(sw, -28.0 + bob), "~~~", 32, _a(COL_GOLD, 0.85))
			_draw_str_c(_p(0.0, 4.0 + bob), "◉", 58, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(-sw, 36.0 + bob), "~ω~", 24, _a(COL_CYAN, 0.85))

		"ang_momentum":
			_draw_ring(52.0, 38.0, ["◎", "●", "◎", "●"], 22, _a(COL_CYAN, 0.78), 1.6)
			_draw_str_c(_p(0.0, bob), "L", 64, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(4.0, -34.0 + bob), "→", 22, _a(COL_GOLD, 0.96))
			_draw_str_c(_p(0.0, 44.0), "r × p", 16, _a(COL_IVORY, 0.82))

		"non_inertial":
			var fl := 1.0 if fmod(_time, 1.6) < 0.8 else -1.0
			_draw_str_c(_p(-22.0 * fl, -6.0 + bob), "S'", 54, _a(COL_CYAN, 1.0))
			_draw_str_c(_p(24.0 * fl, 6.0 - bob), "S''", 48, _a(COL_GOLD, 0.72))
			_draw_str_c(_p(0.0, 46.0), "-ma0", 16, _a(COL_CRIM, 0.88))

		"rolling":
			_draw_str_c(_p(-24.0, -8.0 + bob), "●", 42, _a(COL_IVORY, 1.0))
			_draw_str_c(_p(22.0, 12.0 - bob), "●", 42, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(0.0, 42.0), "30° · μ", 16, _a(COL_CYAN, 0.85))

		"coupled_osc":
			_draw_ring(48.0, 34.0, ["●", "·", "●", "·", "●", "·"], 20, _a(COL_CYAN, 0.85), 0.9)
			_draw_str_c(_p(0.0, bob), "Ω", 62, _a(COL_GOLD, 1.0))

		"hemisphere":
			draw_arc(_p(0.0, 24.0), 48.0 * scale_factor, PI, TAU, 28, _a(COL_GOLD, 0.85), 2.5)
			_draw_str_c(_p(18.0, -24.0 + bob), "●", 26, _a(COL_CYAN, 1.0))
			_draw_str_c(_p(0.0, 42.0), "cosθ=2/3", 15, _a(COL_IVORY, 0.85))

		"accel_boss":
			var ph_col := COL_GOLD if phase_index == 0 else (COL_CYAN if phase_index == 1 else COL_CRIM)
			_draw_ring(64.0, 44.0, ["→", "↓", "←", "↑"], 22, _a(ph_col, 0.72), 1.8 if phase_index >= 2 else 0.7)
			_draw_str_c(_p(0.0, -4.0 + bob), "a", 86, _a(ph_col, 0.24))
			_draw_str_c(_p(0.0, -6.0 + bob), "a", 72, _a(ph_col, 1.0))
			_draw_str_c(_p(0.0, -48.0 + bob), "───▶", 18, _a(COL_IVORY, 0.92))

		"virtual_work":
			_draw_str_c(_p(0.0, -6.0 + bob), "δW", 62, _a(COL_VIO, 0.92))
			_draw_str_c(_p(0.0, 38.0), "N ⊥ δr = 0", 16, _a(COL_IVORY, 0.78))

		"lagrangian":
			_draw_str_c(_p(0.0, -6.0 + bob), "L", 74, _a(COL_VIO, 1.0))
			_draw_str_c(_p(0.0, 40.0), "T - V", 18, _a(COL_IVORY, 0.88))

		"hamilton_jacobi":
			_draw_str_c(_p(0.0, -6.0 + bob), "∂S/∂t", 42, _a(COL_VIO, 1.0))
			_draw_str_c(_p(0.0, 36.0), "+ H = 0", 20, _a(COL_ICE, 0.85))

		"poisson_bracket":
			_draw_str_c(_p(-36.0, bob), "{", 68, _a(COL_VIO, 0.95))
			_draw_str_c(_p(0.0, bob), "f , H", 30, _a(COL_IVORY, 0.95))
			_draw_str_c(_p(36.0, bob), "}", 68, _a(COL_VIO, 0.95))

		"fake_a":
			var jit := sin(_time * 28.0) * 4.5
			var flick := 0.35 + 0.45 * absf(sin(_time * 13.0))
			_draw_str_c(_p(jit - 18.0, -24.0 + bob), "─", 22, _a(COL_VIO, flick * 0.7))
			_draw_str_c(_p(-jit + 22.0, -20.0 - bob), "▶", 22, _a(COL_GOLD, flick * 0.6))
			_draw_str_c(_p(jit, -4.0 + bob), "a", 74, _a(COL_VIO, flick))
			_draw_str_c(_p(-jit * 1.4, -4.0 + bob), "a", 74, _a(COL_CRIM, flick * 0.38))
			_draw_str_c(_p(0.0, 38.0), "× · ×", 16, _a(COL_IVORY, 0.48))

		"noether":
			draw_arc(Vector2.ZERO, 54.0 * scale_factor, 0.0, TAU, 36, _a(COL_IVORY, 0.55), 1.8)
			_draw_str_c(_p(-26.0, bob), "〈", 56, _a(COL_VIO, 0.92))
			_draw_str_c(_p(0.0, bob), "○", 54, _a(COL_IVORY, 1.0))
			_draw_str_c(_p(26.0, bob), "〉", 56, _a(COL_VIO, 0.92))

		"lv1_friction":
			_draw_str_c(_p(0.0, bob), "f", 62, _a(COL_GOLD, 1.0))
			_draw_str_c(_p(0.0, 38.0), "-μN", 16, _a(COL_IVORY, 0.82))

		"lv1_constraint":
			_draw_str_c(_p(0.0, bob), "N/T", 46, _a(COL_CYAN, 1.0))
			_draw_str_c(_p(0.0, 38.0), "⊥", 20, _a(COL_IVORY, 0.85))

		"lv1_coord_q":
			_draw_str_c(_p(0.0, bob), "q", 62, _a(COL_VIO, 1.0))
			_draw_str_c(_p(0.0, 38.0), "q(t)", 16, _a(COL_ICE, 0.85))

		"lv1_mom_p":
			_draw_str_c(_p(0.0, bob), "p", 62, _a(COL_VIO, 1.0))
			_draw_str_c(_p(0.0, 38.0), "∂L/∂q̇", 15, _a(COL_IVORY, 0.85))

		_:
			_draw_str_c(_p(0.0, bob), npc_id, 42, _a(COL_IVORY, 0.9))
