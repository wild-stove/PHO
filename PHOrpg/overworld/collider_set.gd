class_name ColliderSet
extends RefCounted
## 一组静态矩形 + 一个 AABB 推进器。
##
## 刻意不用物理引擎：§2.5 的 AgentBody 自己积分，接物理引擎就会出现第二套速度权威。
## 做法是最朴素也最稳的**分轴推进**：先解 X，再解 Y —— 平台跳跃的常规做法。

var rects: Array = []

func build_from(root: Node) -> void:
	rects.clear()
	_collect(root)

func _collect(node: Node) -> void:
	for c in node.get_children():
		if c is StaticRect:
			if c.enabled:
				rects.append(c)
			continue
		_collect(c)

func is_empty() -> bool:
	return rects.is_empty()

func count() -> int:
	return rects.size()

## 让一个以 pos 为中心、半尺寸 half 的 AABB 移动 delta。
## 返回 {position, blocked_x, blocked_y, on_floor, on_ceiling}
func move_and_collide(pos_in: Vector2, half: Vector2, delta: Vector2) -> Dictionary:
	var pos := pos_in
	var blocked_x := false
	var blocked_y := false
	var on_floor := false
	var on_ceiling := false
	var full := half * 2.0

	# ---- X 轴 ----
	if not is_zero_approx(delta.x):
		pos.x += delta.x
		for r in rects:
			# 兜底：已释放的碰撞体跳过，而不是崩在 world_rect() 上
			if not is_instance_valid(r):
				continue
			var rr: Rect2 = r.world_rect()
			if not Rect2(pos - half, full).intersects(rr):
				continue
			blocked_x = true
			pos.x = (rr.position.x - half.x) if delta.x > 0.0 else (rr.position.x + rr.size.x + half.x)

	# ---- Y 轴 ----
	if not is_zero_approx(delta.y):
		pos.y += delta.y
		for r in rects:
			if not is_instance_valid(r):
				continue
			var rr2: Rect2 = r.world_rect()
			if not Rect2(pos - half, full).intersects(rr2):
				continue
			blocked_y = true
			if delta.y > 0.0:
				pos.y = rr2.position.y - half.y
				on_floor = true
			else:
				pos.y = rr2.position.y + rr2.size.y + half.y
				on_ceiling = true

	return {"position": pos, "blocked_x": blocked_x, "blocked_y": blocked_y, "on_floor": on_floor, "on_ceiling": on_ceiling}
