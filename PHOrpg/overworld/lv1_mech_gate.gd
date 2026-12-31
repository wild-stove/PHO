class_name Lv1MechGate
extends StaticRect
## 第 1 关物理机关联动闸门（如 41-T1 强风联锁闸、42-T6 离心超速联锁闸、40-T2 卡皮察断桥）。
## 关闭时启用实体碰撞并绘制红/琥珀机械栅栏；机关达成物理条件后实时收起、禁用碰撞并转为青光通道。

@export var gate_hint: String = "LOCK"
var is_open: bool = false

func _ready() -> void:
	z_index = 2
	queue_redraw()

func set_open(v: bool) -> void:
	is_open = v
	enabled = not v
	queue_redraw()

func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	var f := NpcVisual._font()
	if is_open:
		# 已收起：两侧暗槽 + 青色通光指示点
		draw_rect(r, Color(0.08, 0.16, 0.22, 0.32), true)
		draw_rect(r, Color("#5ef2e6"), false, 1.4)
		return
	# 锁定态：厚重锻铁红/琥珀警告栅栏
	draw_rect(r, Color("#241418"), true)
	draw_rect(r, Color("#e85d4a"), false, 2.2)
	var horizontal := size.x >= size.y
	if horizontal:
		var x := r.position.x + 12.0
		while x < r.end.x - 8.0:
			draw_line(Vector2(x, r.position.y + 3.0), Vector2(x, r.end.y - 3.0), Color("#f0b43c"), 2.4)
			x += 16.0
		draw_line(Vector2(r.position.x + 2.0, 0.0), Vector2(r.end.x - 2.0, 0.0), Color("#e85d4a"), 3.0)
	else:
		var y := r.position.y + 12.0
		while y < r.end.y - 8.0:
			draw_line(Vector2(r.position.x + 3.0, y), Vector2(r.end.x - 3.0, y), Color("#f0b43c"), 2.4)
			y += 16.0
		draw_line(Vector2(0.0, r.position.y + 2.0), Vector2(0.0, r.end.y - 2.0), Color("#e85d4a"), 3.0)
	if gate_hint != "":
		var tw := f.get_string_size(gate_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(f, Vector2(-tw * 0.5, 4.0), gate_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffe38a"))
