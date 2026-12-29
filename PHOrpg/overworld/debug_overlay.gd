class_name DebugOverlay
extends Node2D
## 工程用判定框可视化。
##
## 按键：
##   F1  总开关
##   F2  门 / 触发区判定框
##   F3  碰撞体判定框
##
## 放在世界坐标里（挂在主场景下、受相机影响），所以画出来的框和地图严丝合缝。
## 交付前整个节点删掉即可，代码不留钩子。

const COLOR_COLLIDER := Color(0.35, 0.95, 0.45, 0.9)
const COLOR_TRIGGER := Color(1.0, 0.85, 0.25, 0.9)
const COLOR_TRIGGER_ACTIVE := Color(1.0, 0.35, 0.25, 1.0)
const COLOR_SPAWN := Color(0.35, 0.75, 1.0, 0.9)
const COLOR_AGENT := Color(1.0, 0.4, 0.85, 1.0)
## 已失效（踩过一次 / 条件不满足）的触发区：**仍然清楚可见**并打叉。
## 原来这里是 alpha 0.25 的白 —— 在灰背景上等于隐形，踩过之后就"框不见了"（踩过这个坑）。
const COLOR_DEAD_ZONE := Color(0.85, 0.85, 0.85, 0.9)

@export var enabled: bool = false
## 调试边框的粗细（用户口径：判定框只在这里显示，画粗一点看得清）。
## 一律用这一条 —— 判定框、门/触发区（含战斗框）、玩家框都是 5 倍粗。
const COLLIDER_LINE_W := 5.0
const TRIGGER_LINE_W := 5.0
const AGENT_LINE_W := 5.0
@export var show_triggers: bool = true
@export var show_colliders: bool = true
@export var show_spawns: bool = true
@export var show_agent: bool = true
## 坐标尺：画面上打出**近景编辑器那套窗口格坐标**（每 5 格一个数字）。
## 控制台 ruler on / ruler off 切换 —— 截图里就带坐标，可以直接指着说"这一格"。
@export var show_ruler: bool = false

var map_manager: Node = null
var player: Node2D = null

var _f1_held: bool = false
var _f2_held: bool = false
var _f3_held: bool = false

## 这里**不再接按键** —— 所有开关都收进调试控制台（~ 打开）：
##   overlay / doors / colliders / spawns / agent
## 这个脚本现在只负责画。
func _process(_delta: float) -> void:
	queue_redraw()

func _manager() -> Node:
	if map_manager == null and is_inside_tree():
		map_manager = get_tree().get_first_node_in_group("map_manager")
	return map_manager

func _agent() -> Node2D:
	if player == null and is_inside_tree():
		var ps := get_tree().get_nodes_in_group("player")
		if not ps.is_empty():
			player = ps[0] as Node2D
	return player

func _draw() -> void:
	if not enabled:
		return
	var mgr := _manager()
	if mgr == null or mgr.current_map == null:
		return
	var map: Node = mgr.current_map

	if show_colliders:
		for n in _walk(map):
			if n is StaticRect and n.enabled:
				draw_rect(n.world_rect(), COLOR_COLLIDER, false, COLLIDER_LINE_W)

	if show_triggers:
		for n in _walk(map):
			if n is TriggerArea:
				_draw_trigger(n)

	if show_spawns:
		for id in map.spawn_ids():
			var sp: Node2D = map.spawn_point(id)
			if sp == null:
				continue
			_draw_cross(sp.global_position, 6.0, COLOR_SPAWN)
			draw_string(ThemeDB.fallback_font, sp.global_position + Vector2(8.0, -6.0), String(id),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COLOR_SPAWN)

	if show_ruler:
		_draw_ruler()

	if show_agent:
		var a := _agent()
		if a != null and a.get("half_extent") != null:
			var half: Vector2 = a.get("half_extent")
			draw_rect(Rect2(a.global_position - half, half * 2.0), COLOR_AGENT, false, AGENT_LINE_W)

## 当前地图的 Scenery（世界 -> 近景窗口格 的换算靠它）
func _scenery() -> Node2D:
	var mgr := _manager()
	if mgr == null or mgr.current_map == null:
		return null
	for n in mgr.current_map.get_children():
		if n is Scenery:
			return n as Node2D
	return null

## 世界坐标 -> 近景窗口格（与编辑器、与 op 的 x/y 同一套坐标）
func world_to_cell(world: Vector2, sc: Node2D) -> Vector2i:
	var p: Vector2 = sc.global_position + sc.origin
	var cs: Vector2 = sc.cell_size
	return Vector2i(int(floor((world.x - p.x) / cs.x)), int(floor((world.y - p.y) / cs.y)))

func _draw_ruler() -> void:
	var sc := _scenery()
	if sc == null:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var vp: Vector2 = get_viewport_rect().size / cam.zoom
	var tl: Vector2 = cam.get_screen_center_position() - vp * 0.5
	var a := world_to_cell(tl, sc)
	var b := world_to_cell(tl + vp, sc)
	var cs: Vector2 = sc.cell_size
	ctx_ruler(a, b, tl, vp, cs)

func ctx_ruler(a: Vector2i, b: Vector2i, tl: Vector2, vp: Vector2, cs: Vector2) -> void:
	var col := Color(0.45, 0.95, 1.0, 0.85)
	var x := (int(floor(float(a.x) / 5.0))) * 5
	while x <= b.x:
		var wx: float = tl.x + (float(x - a.x) + 0.5) * cs.x
		draw_string(ThemeDB.fallback_font, Vector2(wx, tl.y + 11.0), str(x), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		draw_line(Vector2(wx, tl.y), Vector2(wx, tl.y + 5.0), col, 2.0)
		x += 5
	var y := (int(floor(float(a.y) / 5.0))) * 5
	while y <= b.y:
		var wy: float = tl.y + (float(y - a.y) + 0.5) * cs.y
		draw_string(ThemeDB.fallback_font, Vector2(tl.x + 2.0, wy + 9.0), str(y), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		draw_line(Vector2(tl.x, wy), Vector2(tl.x + 5.0, wy), col, 2.0)
		y += 5

func _draw_trigger(t: TriggerArea) -> void:
	var col := COLOR_TRIGGER_ACTIVE if t.inside_count() > 0 else COLOR_TRIGGER
	if not t.enabled:
		col = COLOR_DEAD_ZONE
	var pts := PackedVector2Array()
	if t.shape != null:
		for p in t.shape.outline(t.size):
			pts.append(t.global_transform * p)
	if pts.size() >= 3:
		pts.append(pts[0])
		draw_polyline(pts, col, TRIGGER_LINE_W)
	else:
		draw_rect(Rect2(t.global_position - t.size * 0.5, t.size), col, false, TRIGGER_LINE_W)

	var label := ""
	if t is Portal:
		label = "%s -> %s/%s" % [t.name, t.target_map, t.target_spawn]
	else:
		label = "%s [%d]" % [t.name, t.inside_count()]
	# 细长/超高的框很容易"看着像没画"：中心画个十字，标签放在**中心上方**
	# （原来放在右下角，976 高的框标签会跑到屏幕外，等于没有）。
	_draw_cross(t.global_position, 10.0, col, TRIGGER_LINE_W)
	if not t.enabled:
		# 失效态：中心打个叉，标签写明白，免得以后又"明明该有框却看不到"
		var cc := t.global_position
		draw_line(cc + Vector2(-9.0, -9.0), cc + Vector2(9.0, 9.0), col, TRIGGER_LINE_W)
		draw_line(cc + Vector2(-9.0, 9.0), cc + Vector2(9.0, -9.0), col, TRIGGER_LINE_W)
		label = label + "（已失效）"
	draw_string(ThemeDB.fallback_font, t.global_position + Vector2(-40.0, -14.0), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)

func _draw_cross(pos: Vector2, r: float, col: Color, w: float = 1.0) -> void:
	draw_line(pos - Vector2(r, 0.0), pos + Vector2(r, 0.0), col, w)
	draw_line(pos - Vector2(0.0, r), pos + Vector2(0.0, r), col, w)

func _walk(node: Node) -> Array:
	var out: Array = []
	_collect(node, out)
	return out

func _collect(node: Node, out: Array) -> void:
	for c in node.get_children():
		out.append(c)
		_collect(c, out)
