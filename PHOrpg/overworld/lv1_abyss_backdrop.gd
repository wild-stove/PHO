class_name Lv1AbyssBackdrop
extends Node2D
## 第 1 关独立远景/背景层（z_index = -20）：只画深渊底色与远处稀疏桥墩剪影，彻底与前景地表解耦。

@export var bounds_size: Vector2 = Vector2(5600.0, 3600.0)
@export var origin_offset: Vector2 = Vector2(-1400.0, -900.0)
@export var bg_color: Color = Color("#07090f")

func _ready() -> void:
	z_index = -20
	queue_redraw()

func _draw() -> void:
	var f := NpcVisual._font()
	draw_rect(Rect2(origin_offset, bounds_size), bg_color, true)
	# 极低对比远景支撑钢柱剪影（静默提供空间纵深，绝不抢前景）
	var col_col := Color("#0c101b")
	var col_glyph := Color("#161d2e")
	var x := origin_offset.x + 220.0
	while x < origin_offset.x + bounds_size.x - 160.0:
		var r := Rect2(x, origin_offset.y, 28.0, bounds_size.y)
		draw_rect(r, col_col, true)
		var y := origin_offset.y + 36.0
		while y < origin_offset.y + bounds_size.y:
			draw_string(f, Vector2(x + 4.0, y), "║╳", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col_glyph)
			y += 36.0
		x += 480.0
