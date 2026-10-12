class_name ActionFragment
extends RefCounted
## 行动碎片：战场里漂浮的字符。玩家走到它上面即拾取，菜单弹出、弹幕定格。
##
## **不再只是静止的有限个**（用户指出的核心问题：碎片/弹幕/玩家三者彼此无关）。
## 现在碎片有自己的运动模式，并且战场会按间隔补充 —— 具体手感后面再打磨，
## 这一版的目标是**先把机制跑通**。
##
## 运动模式故意做得小：够表达"会动"就行，别一上来堆参数。
enum Mode {
	STATIC,   ## 不动（仍然是合法的一种，用作对照）
	ORBIT,    ## 绕 home 缓慢画圆
	DRIFT,    ## 直线漂移，撞到战场边界反弹
}

var index: int = 0
var pos: Vector2 = Vector2.ZERO
var ch: String = "#"
var radius: float = 14.0
var taken: bool = false

## ---- 运动状态（新增）----
var home: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var mode: int = Mode.STATIC
var phase: float = 0.0
var orbit_r: float = 26.0
var spin: float = 0.0

func _init(p_index: int = 0, p_pos: Vector2 = Vector2.ZERO, p_ch: String = "#") -> void:
	index = p_index
	pos = p_pos
	home = p_pos
	ch = p_ch

## 配置运动。mode 见上方枚举；rng 用来给每个碎片不同的相位/半径，避免整齐划一。
func set_motion(p_mode: int, rng: RandomNumberGenerator) -> void:
	mode = p_mode
	phase = rng.randf() * TAU
	spin = rng.randf_range(0.5, 1.1)
	orbit_r = rng.randf_range(18.0, 40.0)
	vel = Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(18.0, 34.0)

## 每帧推进。arena 用来把漂移的碎片挡在战场内（不挡的话它会飘出去再也拿不到）。
func advance(delta: float, arena: Rect2) -> void:
	if taken:
		return
	phase += delta * spin
	match mode:
		Mode.ORBIT:
			pos = home + Vector2(cos(phase), sin(phase)) * orbit_r
		Mode.DRIFT:
			pos += vel * delta
			var m := radius + 6.0
			if pos.x < arena.position.x + m:
				pos.x = arena.position.x + m
				vel.x = absf(vel.x)
			elif pos.x > arena.end.x - m:
				pos.x = arena.end.x - m
				vel.x = -absf(vel.x)
			if pos.y < arena.position.y + m:
				pos.y = arena.position.y + m
				vel.y = absf(vel.y)
			elif pos.y > arena.end.y - m:
				pos.y = arena.end.y - m
				vel.y = -absf(vel.y)
		_:
			pass

func contains(point: Vector2) -> bool:
	if taken:
		return false
	return point.distance_squared_to(pos) <= radius * radius

func take() -> void:
	taken = true
