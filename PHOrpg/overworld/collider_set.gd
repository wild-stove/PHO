class_name ColliderSet
extends RefCounted
## 一组静态矩形 + 一个 AABB 推进器。
##
## 刻意不用物理引擎：§2.5 的 AgentBody 自己积分，接物理引擎就会出现第二套速度权威。
## 做法是最朴素也最稳的**分轴推进**：先解 X，再解 Y —— 平台跳跃的常规做法。

var rects: Array = []
var ellipses: Array = []

func build_from(root: Node) -> void:
	rects.clear()
	ellipses.clear()
	_collect(root)

func _collect(node: Node) -> void:
	for c in node.get_children():
		if c is StaticRect:
			if c.enabled:
				rects.append(c)
			continue
		if c is StaticEllipse:
			if c.enabled:
				ellipses.append(c)
			continue
		_collect(c)

func is_empty() -> bool:
	return rects.is_empty() and ellipses.is_empty()

func count() -> int:
	return rects.size() + ellipses.size()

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
			# 兜底：已释放或动态关闭（如解谜闸门开启）的碰撞体跳过
			if not is_instance_valid(r) or not r.enabled:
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
			if not is_instance_valid(r) or not r.enabled:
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

	# ---- 椭圆解析碰撞（丝滑切向贴弧，零阶梯卡顿）----
	for e in ellipses:
		if not is_instance_valid(e):
			continue
		var el := e as StaticEllipse
		var ctr := el.global_position
		if not el.hollow:
			var er := el.radii + half
			if er.x <= 0.001 or er.y <= 0.001:
				continue
			var u := Vector2((pos.x - ctr.x) / er.x, (pos.y - ctr.y) / er.y)
			var lsq := u.length_squared()
			if lsq < 1.0:
				var dir := u.normalized() if lsq > 0.00001 else Vector2(0.0, 1.0)
				pos = Vector2(ctr.x + dir.x * er.x, ctr.y + dir.y * er.y)
		else:
			if el.in_opening(pos) or el.in_opening(pos_in):
				continue
			var er := Vector2(maxf(el.radii.x - half.x, 1.0), maxf(el.radii.y - half.y, 1.0))
			var u := Vector2((pos.x - ctr.x) / er.x, (pos.y - ctr.y) / er.y)
			var lsq := u.length_squared()
			if lsq > 1.0:
				var dir := u.normalized()
				pos = Vector2(ctr.x + dir.x * er.x, ctr.y + dir.y * er.y)

	return {"position": pos, "blocked_x": blocked_x, "blocked_y": blocked_y, "on_floor": on_floor, "on_ceiling": on_ceiling}
