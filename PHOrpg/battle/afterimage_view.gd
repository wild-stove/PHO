class_name AfterimageView
extends Node2D
## 画「i」留下的残影。**只管画** —— 位置、寿命、吸弹幕都在战斗层算。
##
## 单独一个节点是因为 ⟨BattleLayer⟩ 是 CanvasLayer（不是 CanvasItem），自己没有 _draw。

var images: Array = []

func set_images(list: Array) -> void:
	images = list
	queue_redraw()

func image_count() -> int:
	return images.size()

func _draw() -> void:
	for a in images:
		var life := float(a.get("life", 0.0))
		var max_life := maxf(float(a.get("max_life", 1.0)), 0.001)
		var t := clampf(life / max_life, 0.0, 1.0)
		var pos: Vector2 = a.get("pos", Vector2.ZERO)
		draw_rect(Rect2(pos - Vector2(7.0, 18.0), Vector2(14.0, 36.0)),
			Color(0.55, 0.8, 1.0, 0.30 * t), true)
		draw_rect(Rect2(pos - Vector2(7.0, 18.0), Vector2(14.0, 36.0)),
			Color(0.3, 0.6, 1.0, 0.55 * t), false, 1.0)
