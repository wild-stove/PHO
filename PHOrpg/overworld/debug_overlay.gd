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
const COLOR_DEAD_ZONE := Color(1.0, 1.0, 1.0, 0.25)

@export var enabled: bool = true
@export var show_triggers: bool = true
@export var show_colliders: bool = true
@export var show_spawns: bool = true
@export var show_agent: bool = true

var map_manager: Node = null
var player: Node2D = null

var _f1_held: bool = false
var _f2_held: bool = false
var _f3_held: bool = false

func _process(_delta: float) -> void:
	# 自己做上升沿：程序化注入的输入不会设置 just_pressed（见计划里的坑 15）
	var f1 := Input.is_key_pressed(KEY_F1)
	if f1 and not _f1_held:
		enabled = not enabled
	_f1_held = f1

	var f2 := Input.is_key_pressed(KEY_F2)
	if f2 and not _f2_held:
		show_triggers = not show_triggers
	_f2_held = f2

	var f3 := Input.is_key_pressed(KEY_F3)
	if f3 and not _f3_held:
		show_colliders = not show_colliders
	_f3_held = f3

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
				draw_rect(n.world_rect(), COLOR_COLLIDER, false, 1.0)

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

	if show_agent:
		var a := _agent()
		if a != null and a.get("half_extent") != null:
			var half: Vector2 = a.get("half_extent")
			draw_rect(Rect2(a.global_position - half, half * 2.0), COLOR_AGENT, false, 1.0)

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
		draw_polyline(pts, col, 1.0)
	else:
		draw_rect(Rect2(t.global_position - t.size * 0.5, t.size), col, false, 1.0)

	var label := ""
	if t is Portal:
		label = "%s -> %s/%s" % [t.name, t.target_map, t.target_spawn]
	else:
		label = "%s [%d]" % [t.name, t.inside_count()]
	draw_string(ThemeDB.fallback_font, t.global_position + t.size * 0.5 + Vector2(4.0, 12.0), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)

func _draw_cross(pos: Vector2, r: float, col: Color) -> void:
	draw_line(pos - Vector2(r, 0.0), pos + Vector2(r, 0.0), col, 1.0)
	draw_line(pos - Vector2(0.0, r), pos + Vector2(0.0, r), col, 1.0)

func _walk(node: Node) -> Array:
	var out: Array = []
	_collect(node, out)
	return out

func _collect(node: Node, out: Array) -> void:
	for c in node.get_children():
		out.append(c)
		_collect(c, out)
