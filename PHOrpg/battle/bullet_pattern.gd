@tool
class_name BulletPattern
extends Resource
## 一条弹幕样式：发什么字符、多久发一次、往哪飞、打不打人。
##
## 复用 §2.3 那套运动运行时 —— 弹幕和「树碎裂」用的是同一批 Seeder / Motion / Appearance，
## 所以这里没有新的运动代码，只有「什么时候发、发几个、发什么字符」。
##
## 运动栈可以直接挂 GlyphMotion 资源（代码里构造），也可以用 preset 快捷指定。
## 之所以要 preset：内层类（GlyphMotions.Linear 之类）**无法被 .tres 序列化**，
## preset 让弹幕样式仍然能写进关卡数据（见计划里的坑 14）。

enum MotionPreset { NONE, LINEAR, LINEAR_DRAG, LINEAR_DRAG_GRAVITY, SPIRAL, SPIRAL_OUT }
enum GlyphOrder { SEQUENTIAL, RANDOM, FIXED }

@export var id: String = ""
@export_multiline var glyphs: String = ""
@export var glyph_order: GlyphOrder = GlyphOrder.SEQUENTIAL

@export_group("节奏")
@export var interval: float = 0.6
@export var emitters: int = 1
@export var start_delay: float = 0.0
## < 0 = 无限
@export var duration: float = -1.0
## -1 = 所有阶段都能用
@export var phase_index: int = -1
## 发射点相对**战场中心**的偏移。默认在右边缘 (460,0)；
## 想让弹幕从中心向四周扩散、或从左侧来，就在这里改。
@export var origin_offset: Vector2 = Vector2(460.0, 0.0)

@export_group("运动")
@export var preset: MotionPreset = MotionPreset.LINEAR_DRAG
@export var speed: float = 120.0
@export var direction: Vector2 = Vector2.LEFT
## 多个发射器之间的角度散布
@export var spread_degrees: float = 0.0
## 多个发射器的**出生点**散布半径。0 = 都从同一点发射。
## 螺旋类运动是把「出生点」当圆心的（Spiral 忽略初速），所以要让它们散开必须改出生点，
## 光改方向没用。
@export var emitter_radius: float = 0.0
## > 0 时按距离产生「波前」式逐字延迟
@export var wave_speed: float = 900.0
@export var drag: float = 0.8
@export var gravity: float = 0.0
@export var angular: float = 0.0

@export_group("伤害与外观")
@export var is_bullet: bool = true
@export var damage: float = 1.0
@export var hit_radius: float = 9.0
@export var font_size: int = 20
@export var color: Color = Color(0.95, 0.9, 0.7)
@export var lifetime: float = 8.0
@export var fade_out: bool = false

## 直接挂运动组件（代码构造时用）。为空则按 preset 生成。
@export var motions: Array = []
@export var appearances: Array = []

# ---------------------------------------------------------------- 构造栈

func build_motions() -> Array:
	if not motions.is_empty():
		return motions
	match preset:
		MotionPreset.LINEAR:
			return [GlyphMotions.Linear.new()]
		MotionPreset.LINEAR_DRAG:
			return [GlyphMotions.Linear.new(), GlyphMotions.Drag.new(drag)]
		MotionPreset.LINEAR_DRAG_GRAVITY:
			return [GlyphMotions.Linear.new(), GlyphMotions.Drag.new(drag), GlyphMotions.Gravity.new(Vector2(0.0, gravity))]
		MotionPreset.SPIRAL:
			return [GlyphMotions.Spiral.new(angular, speed)]
		MotionPreset.SPIRAL_OUT:
			return [GlyphMotions.Spiral.new(angular, speed), GlyphMotions.Drag.new(drag)]
	return []

func build_appearances() -> Array:
	if not appearances.is_empty():
		return appearances
	if fade_out:
		return [GlyphAppearances.Fade.new()]
	return []

func base_direction() -> Vector2:
	if direction.length_squared() > 0.0001:
		return direction.normalized()
	return Vector2.LEFT

## 每个发射器的方向。emitters > 1 且给了 spread 时按角度均分。
func emitter_directions(count: int) -> Array:
	var out: Array = []
	var n := maxi(count, 1)
	var base := base_direction()
	if n <= 1 or is_zero_approx(spread_degrees):
		for _i in range(n):
			out.append(base)
		return out
	var spread := deg_to_rad(spread_degrees)
	var step := spread / float(n - 1)
	var start := -spread * 0.5
	for i in range(n):
		out.append(base.rotated(start + step * float(i)))
	return out

## 初态：沿方向推进（弹幕发射器自身已有节拍，不再叠加随序号累积的延迟，避免高射速战斗子弹未出生先超时）。
func build_seeder() -> GlyphSeeder:
	return GlyphSeeders.Line.new(base_direction(), speed, 0.0)

## 第 index 个发的字符。
func glyph_at(index: int) -> String:
	if glyphs.is_empty():
		return "?"
	match glyph_order:
		GlyphOrder.RANDOM:
			var i := int(GlyphSeeder.rand01(index, 11) * float(glyphs.length())) % glyphs.length()
			return glyphs.substr(i, 1)
		GlyphOrder.FIXED:
			return glyphs.substr(0, 1)
		_:
			return glyphs.substr(index % glyphs.length(), 1)
