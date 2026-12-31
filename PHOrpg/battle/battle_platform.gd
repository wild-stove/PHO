class_name BattlePlatform
extends Node2D
## 战斗盒内平台踏板（第 1 关起供蓝奇点重力控制 + 平台跳跃使用）。
## 支持静态与简谐往复运动，支持相对重力方向的单向穿底落地。

@export var size: Vector2 = Vector2(140.0, 14.0)
@export var one_way: bool = true
@export var amplitude: Vector2 = Vector2.ZERO
@export var omega: float = 0.0
@export var phase: float = 0.0
@export var accent_color: Color = Color("#5ef2e6")

var base_pos: Vector2 = Vector2.ZERO
var frame_delta: Vector2 = Vector2.ZERO
var _t: float = 0.0

func _ready() -> void:
	z_index = 4
	if base_pos == Vector2.ZERO:
		base_pos = global_position
	queue_redraw()

func setup(pos: Vector2, sz: Vector2, amp: Vector2 = Vector2.ZERO, w: float = 0.0, ph: float = 0.0, is_one_way: bool = true) -> void:
	base_pos = pos
	global_position = pos
	size = sz
	amplitude = amp
	omega = w
	phase = ph
	one_way = is_one_way
	frame_delta = Vector2.ZERO
	_t = 0.0
	queue_redraw()

func step_platform(delta: float) -> void:
	var prev := global_position
	_t += delta
	if omega != 0.0 and amplitude != Vector2.ZERO:
		global_position = base_pos + amplitude * sin(_t * omega + phase)
	frame_delta = global_position - prev
	queue_redraw()

func world_rect() -> Rect2:
	return Rect2(global_position - size * 0.5, size)

func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	# 深蓝底托 + 锐利亮青踏板边线 + 顶部高亮面（一眼识别可落脚）
	draw_rect(Rect2(r.position + Vector2(0.0, 3.0), r.size), Color(0.0, 0.0, 0.0, 0.45), true)
	draw_rect(r, Color("#111b2e"), true)
	draw_rect(r, Color(accent_color.r, accent_color.g, accent_color.b, 0.72), false, 1.4)
	draw_line(
		Vector2(r.position.x + 2.0, r.position.y + 1.5),
		Vector2(r.end.x - 2.0, r.position.y + 1.5),
		accent_color.lerp(Color.WHITE, 0.35),
		2.2
	)
	# 踏板内细刻度点，强化物理实验平台质感
	var step := 18.0
	var x := r.position.x + 12.0
	while x < r.end.x - 8.0:
		draw_line(
			Vector2(x, r.position.y + 5.0),
			Vector2(x + 6.0, r.position.y + 5.0),
			Color(accent_color.r, accent_color.g, accent_color.b, 0.38),
			1.2
		)
		x += step
