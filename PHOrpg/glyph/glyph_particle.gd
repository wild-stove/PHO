class_name GlyphParticle
extends RefCounted
## 一个「自由态的字符」。
##
## 粒子层只认**世界坐标** —— 网格的变换与形变在 shatter() 时就结算完了。
## 渲染器只认这一层；motion / appearance 只允许改这里的字段。

var ch: String = "?"              # 显示字符（单字符）
var pos: Vector2 = Vector2.ZERO   # 世界坐标
var vel: Vector2 = Vector2.ZERO
var rot: float = 0.0
var scale: float = 1.0
var skew: float = 0.0
var color: Color = Color.WHITE
var font_size: int = 16
var z: int = 0

var age: float = 0.0
var delay: float = 0.0            # 逐字延迟：age < delay 时不运动、不渲染
var lifetime: float = 1.0
var alive: bool = true

var phase: float = 0.0            # 通用相位/计时器，供外观块（换字、闪烁）使用
var seed_value: int = 0           # 稳定随机种子（抖动/换字/散布都靠它，保证可复现）
var home: Vector2 = Vector2.ZERO  # 出生位置（seek / 螺旋的默认中心）

# ---- 弹幕属性。装饰粒子保持默认值即可 ----
var is_bullet: bool = false
var damage: float = 0.0
var hit_radius: float = 9.0

func is_born() -> bool:
	return age >= delay

## 生命进度 0..1（delay 之后才开始计时）。
func progress() -> float:
	var span: float = maxf(lifetime - delay, 0.0001)
	return clampf((age - delay) / span, 0.0, 1.0)

func reset() -> void:
	age = 0.0
	delay = 0.0
	lifetime = 1.0
	alive = false
	vel = Vector2.ZERO
	rot = 0.0
	scale = 1.0
	skew = 0.0
	color = Color.WHITE
	z = 0
	phase = 0.0
	seed_value = 0
	home = Vector2.ZERO
	is_bullet = false
	damage = 0.0
	hit_radius = 9.0
