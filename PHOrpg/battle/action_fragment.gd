class_name ActionFragment
extends RefCounted
## 行动碎片 (#)：由 BOSS 本体/弹幕机制在战场上动态释放的可拾取节点。
## 玩家触碰后拾取 -> 弹幕定格 -> Windows 菜单弹出。
##
## 运动模式：
##   STATIC       : 静止（兼容测试/定点配置）
##   ORBIT        : 绕 home 缓慢公转（可用于单位圆共轭点、绕核轨道）
##   DRIFT        : 直线漂移，撞边界反弹（矩阵正交滑行等）
##   SLIDE_DAMPED : 从 BOSS 部位高速推出后阻尼减速悬停（∫ 横浪、∂ 尾迹、融合体 P1/P2）
##   WAVE_BRIDGE  : 沿轴线往返正弦摆动（融合体 P3 金色傅里叶波桥、∮ 环内奇点间穿梭）
##   EVADE_DAMPED : lim 专属芝诺碎片——玩家靠近时短暂退缩但逃逸能量衰减，终会被追上

enum Mode {
	STATIC,
	ORBIT,
	DRIFT,
	SLIDE_DAMPED,
	WAVE_BRIDGE,
	EVADE_DAMPED,
}

var index: int = 0
var pos: Vector2 = Vector2.ZERO
var ch: String = "#"
var radius: float = 14.0
var taken: bool = false

var home: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var mode: int = Mode.STATIC
var phase: float = 0.0
var orbit_r: float = 26.0
var spin: float = 0.0
var drag: float = 1.6
## WAVE_BRIDGE 端点 B（A 为 home）
var target: Vector2 = Vector2.ZERO
## EVADE_DAMPED 剩余退缩能量（1.0 -> 0.0，避免玩家永远追不上）
var evade_energy: float = 1.0

## 有限寿命（< 0 表示永不过期，保持旧测试兼容）
var age: float = 0.0
var max_life: float = -1.0

func _init(p_index: int = 0, p_pos: Vector2 = Vector2.ZERO, p_ch: String = "#") -> void:
	index = p_index
	pos = p_pos
	home = p_pos
	target = p_pos
	ch = p_ch

func set_motion(p_mode: int, rng: RandomNumberGenerator) -> void:
	mode = p_mode
	phase = rng.randf() * TAU
	spin = rng.randf_range(0.5, 1.1)
	orbit_r = rng.randf_range(18.0, 40.0)
	vel = Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(18.0, 34.0)

func is_expired() -> bool:
	return max_life > 0.0 and age >= max_life

func life_ratio() -> float:
	if max_life <= 0.0:
		return 1.0
	return clampf(1.0 - age / max_life, 0.0, 1.0)

func advance(delta: float, arena: Rect2, player_pos: Vector2 = Vector2.ZERO) -> void:
	if taken:
		return
	age += delta
	phase += delta * spin
	var m := radius + 16.0
	var min_x := arena.position.x + m
	var max_x := arena.end.x - m
	var min_y := arena.position.y + m
	var max_y := arena.end.y - m

	match mode:
		Mode.ORBIT:
			pos = home + Vector2(cos(phase), sin(phase)) * orbit_r
			pos.x = clampf(pos.x, min_x, max_x)
			pos.y = clampf(pos.y, min_y, max_y)
		Mode.DRIFT:
			pos += vel * delta
			if pos.x < min_x:
				pos.x = min_x
				vel.x = absf(vel.x)
			elif pos.x > max_x:
				pos.x = max_x
				vel.x = -absf(vel.x)
			if pos.y < min_y:
				pos.y = min_y
				vel.y = absf(vel.y)
			elif pos.y > max_y:
				pos.y = max_y
				vel.y = -absf(vel.y)
		Mode.SLIDE_DAMPED:
			pos += vel * delta
			vel *= exp(-maxf(drag, 0.0) * delta)
			if pos.x < min_x:
				pos.x = min_x
				vel.x = absf(vel.x) * 0.45
			elif pos.x > max_x:
				pos.x = max_x
				vel.x = -absf(vel.x) * 0.45
			if pos.y < min_y:
				pos.y = min_y
				vel.y = absf(vel.y) * 0.45
			elif pos.y > max_y:
				pos.y = max_y
				vel.y = -absf(vel.y) * 0.45
		Mode.WAVE_BRIDGE:
			var t := 0.5 + 0.5 * sin(phase)
			var base := home.lerp(target, t)
			var perp := (target - home).orthogonal()
			var n := perp.normalized() if perp.length_squared() > 1.0 else Vector2.UP
			pos = base + n * sin(phase * 2.0) * orbit_r
			pos.x = clampf(pos.x, min_x, max_x)
			pos.y = clampf(pos.y, min_y, max_y)
		Mode.EVADE_DAMPED:
			# 先按初速滑出，再在玩家靠近时产生“芝诺式”渐弱退缩
			pos += vel * delta
			vel *= exp(-maxf(drag, 0.8) * delta)
			if player_pos != Vector2.ZERO and evade_energy > 0.05:
				var away := pos - player_pos
				var dist := away.length()
				if dist < 135.0 and dist > 1.0:
					var push := away.normalized() * (95.0 * evade_energy)
					pos += push * delta
					evade_energy = maxf(evade_energy - delta * 0.55, 0.0)
			pos.x = clampf(pos.x, min_x, max_x)
			pos.y = clampf(pos.y, min_y, max_y)
		_:
			pass

func contains(point: Vector2) -> bool:
	if taken or is_expired():
		return false
	return point.distance_squared_to(pos) <= radius * radius

func take() -> void:
	taken = true
