class_name GlyphGrid
extends Node2D
## 字符网格 —— 字符的"出生点"（布局态），**不是渲染终态**。
##
## 每个网格自带局部坐标系（位置/旋转/缩放/斜切），网格之间互不对齐、可重叠。
## 粒子层只认世界坐标，所以 shatter() 会把「网格变换 + 非线性形变」一次性结算掉。

@export var font: Font
@export var font_size: int = 16
@export var cell_size: Vector2 = Vector2(12.0, 18.0)
@export var origin: Vector2 = Vector2.ZERO
@export var color: Color = Color.WHITE
@export var warp: GlyphWarp

var _lines: PackedStringArray = PackedStringArray()
var _shattered: bool = false
var _time: float = 0.0

func _process(delta: float) -> void:
	if warp != null:
		_time += delta
		queue_redraw()

# ---------------------------------------------------------------- 布局

func set_text(new_lines: Array) -> void:
	_lines = PackedStringArray()
	for l in new_lines:
		_lines.append(str(l))
	_rebuild_cells()
	_shattered = false
	queue_redraw()

func lines() -> PackedStringArray:
	return _lines

func columns() -> int:
	var m := 0
	for l in _lines:
		m = maxi(m, l.length())
	return m

func rows() -> int:
	return _lines.size()

func char_at(col: int, row: int) -> String:
	if row < 0 or row >= _lines.size():
		return ""
	var line: String = _lines[row]
	if col < 0 or col >= line.length():
		return ""
	return line.substr(col, 1)

## 可见字符总数（空格不算）
func glyph_count() -> int:
	var n := 0
	for l in _lines:
		for i in range(l.length()):
			if not l.substr(i, 1).strip_edges().is_empty():
				n += 1
	return n

func local_of(col: int, row: int) -> Vector2:
	return origin + Vector2(float(col) * cell_size.x, float(row) * cell_size.y)

# ---------------------------------------------------------------- 形变与坐标

## 形变后的局部坐标 -> [pos, rot, scale]
func sample(local: Vector2) -> Array:
	if warp == null:
		return [local, 0.0, 1.0]
	return warp.warp(local, {"time": _time})

## 局部 -> 世界（网格变换 + 形变一起结算）
func to_world(local: Vector2) -> Array:
	var s: Array = sample(local)
	var m := global_transform
	var lp: Vector2 = s[0]
	var pos: Vector2 = m * lp
	var rot: float = m.get_rotation() + float(s[1])
	var sc: float = m.get_scale().x * float(s[2])
	return [pos, rot, sc]

# ---------------------------------------------------------------- 破碎

func is_shattered() -> bool:
	return _shattered

## 解构成粒子。返回生成的粒子数。
## ctx 里可以放 "origin"（爆心，默认网格原点）、"target" 等，供 seeder 使用。
func shatter(field: GlyphField, seeder: GlyphSeeder, extra_ctx: Dictionary = {}) -> int:
	if field == null:
		push_error("GlyphGrid.shatter: field 不能为空")
		return 0
	var ctx: Dictionary = extra_ctx.duplicate()
	if not ctx.has("origin"):
		ctx["origin"] = global_position + origin

	var cells: Array = []
	for row in range(_lines.size()):
		var line: String = _lines[row]
		for col in range(line.length()):
			var c := line.substr(col, 1)
			if not c.strip_edges().is_empty():
				cells.append([col, row, c])

	var total := cells.size()
	var made := 0
	for i in range(total):
		var cell: Array = cells[i]
		var col := int(cell[0])
		var row := int(cell[1])
		var world: Array = to_world(local_of(col, row))
		var wpos: Vector2 = world[0]

		var p = field.acquire()
		p.ch = String(cell[2])
		p.pos = wpos
		p.home = wpos
		p.rot = float(world[1])
		p.scale = float(world[2])
		p.font_size = font_size
		p.color = color
		p.seed_value = (col * 73856093) ^ (row * 19349663)
		seeder.seed(p, i, total, ctx)
		made += 1

	_shattered = true
	visible = false
	return made

# ---------------------------------------------------------------- 绘制（布局态）

## ---------------------------------------------------------------- 绘制用的格子缓存
## 原来 _draw 逐格做 substr + strip_edges（两次字符串分配），空格子也照做。
## 远景 240x120 = 28800 格、其中 96% 是空格 —— 等于每帧白做五万多次分配，帧率被压到 4。
## 现在只缓存**非空格**：远景从 28800 降到约 1200，缩了 20 倍以上。
var _cells: PackedInt32Array = PackedInt32Array()   ## 每两个一组：(col, row)


func _rebuild_cells() -> void:
	# **零分配**：原来用 line[col] 取单字符，每格分配一个 String。
	# 远景 120x240 = 28800 格，而滑动时 set_text 每帧都被调用 ——
	# 实测滑动期间 set_text 被调 40 次 = 115 万次分配，帧率掉到 9。
	# 改成 unicode_at()（返回 int，不分配），只记 (col,row)；
	# 字符留到 _draw 里、**只对真正要画的格子**取（远景约 1755 格）。
	_cells.clear()
	for row in range(_lines.size()):
		var line: String = _lines[row]
		var n := line.length()
		for col in range(n):
			var u := line.unicode_at(col)
			if u == 32 or u == 9 or u == 10:
				continue
			_cells.append(col)
			_cells.append(row)

func _draw() -> void:
	if font == null or _shattered:
		return
	var nc := _cells.size() / 2
	for i in range(nc):
		var col := _cells[i * 2]
		var row := _cells[i * 2 + 1]
		var c: String = _lines[row][col]
		if true:
			var s: Array = sample(local_of(col, row))
			var lp: Vector2 = s[0]
			var m := Transform2D(float(s[1]), Vector2(float(s[2]), float(s[2])))
			m.origin = lp
			draw_set_transform_matrix(m)
			draw_char(font, Vector2.ZERO, c, font_size, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)
