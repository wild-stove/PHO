class_name MapManager
extends Node
## 地图切换的**唯一入口**。表现层，所以挂在主场景而不是 autoload —— 进度才在 Progress。
##
## 一帧最多传送一次：挡住"玩家一帧内同时压到两个门""切图完成的同一帧又立刻触发"这类级联。
## 它**不**阻止玩家自己走进另一个门 —— 那是设计问题，不是代码问题。
##
## 场景引用（map_layer / entity_layer / fade_layer / player）留空时会按名字自动解析，
## 所以主场景只要把节点命名对就行，不需要在编辑器里逐个挂引用。

signal map_loaded(map_id: String)
signal map_unloaded(map_id: String)

const GROUP := "map_manager"
const MAP_LAYER_NAME := "MapLayer"
const ENTITY_LAYER_NAME := "EntityLayer"
const FADE_LAYER_NAME := "FadeLayer"

@export var registry: MapRegistry
@export var map_layer: Node
@export var entity_layer: Node
@export var fade_layer: CanvasLayer
@export var player: Node2D

var current_map_id: String = ""
var current_map: MapRoot = null

var _in_flight: bool = false
var _teleport_frame: int = -1
var _fade: ColorRect = null

func _ready() -> void:
	add_to_group(GROUP)
	_resolve_refs()
	_ensure_fade()

## 没在编辑器里挂引用时的兜底解析。
func _resolve_refs() -> void:
	var host := get_parent()
	if host != null:
		if map_layer == null:
			map_layer = host.get_node_or_null(MAP_LAYER_NAME)
		if entity_layer == null:
			entity_layer = host.get_node_or_null(ENTITY_LAYER_NAME)
		if fade_layer == null:
			fade_layer = host.get_node_or_null(FADE_LAYER_NAME) as CanvasLayer
	if player == null and is_inside_tree():
		var ps := get_tree().get_nodes_in_group("player")
		if not ps.is_empty():
			player = ps[0] as Node2D

func _ensure_fade() -> void:
	if fade_layer == null or _fade != null:
		return
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade.anchor_right = 1.0
	_fade.anchor_bottom = 1.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(_fade)

func is_switching() -> bool:
	return _in_flight

## 唯一入口。duration < 0 表示用目标地图的默认过渡时长。
func goto(map_id: String, spawn_id: String, agent: Node = null, duration: float = -1.0) -> bool:
	var frame := Engine.get_process_frames()
	if _teleport_frame == frame:
		return false
	_teleport_frame = frame

	if _in_flight:
		return false
	if registry == null or not registry.has_map(map_id):
		push_error("MapManager.goto: 未注册的地图 id -> %s" % map_id)
		return false

	var packed: PackedScene = load(registry.scene_path(map_id))
	if packed == null:
		push_error("MapManager.goto: 场景加载失败 -> %s" % registry.scene_path(map_id))
		return false
	var map_root: MapRoot = packed.instantiate() as MapRoot
	if map_root == null:
		push_error("MapManager.goto: 场景根不是 MapRoot -> %s" % registry.scene_path(map_id))
		return false

	var dur := duration
	if dur < 0.0:
		dur = map_root.transition_duration

	_in_flight = true

	# 1) 卸载旧图前收集状态
	if current_map != null:
		Progress.set_map_state(current_map_id, current_map.collect_state())

	# 2) 淡出
	await _fade_to(1.0, dur)

	# 3) 换图
	if current_map != null:
		map_unloaded.emit(current_map_id)
		current_map.queue_free()
		current_map = null
	if map_layer != null:
		map_layer.add_child(map_root)
	current_map = map_root
	current_map_id = map_id

	# 4) 状态回灌（玩家落地前）
	map_root.deliver_state(Progress.map_state(map_id))

	# 5) 移动模型覆盖（入图 push、出图 pop）+ 碰撞集注入
	_apply_movement_model(map_root)
	_apply_colliders(map_root)

	# 6) 放玩家：位置 = spawn 点，速度清零 + 套用摄像机边界
	var target_agent: Node = agent if agent != null else player
	var spawn_node := map_root.spawn_point(spawn_id)
	if spawn_node == null:
		spawn_node = map_root.spawn_point(map_root.default_spawn)
	if spawn_node != null and target_agent is Node2D:
		var a := target_agent as Node2D
		a.global_position = spawn_node.global_position
		if a.get("velocity") != null:
			a.set("velocity", Vector2.ZERO)
	_apply_camera_limits(map_root)

	# 7) 记账（读档回到原位）
	Progress.last_map = map_id
	Progress.last_spawn = spawn_id

	# 8) 淡入
	await _fade_to(0.0, dur)

	_in_flight = false
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_for_map", map_id)
	map_loaded.emit(map_id)
	return true

# ---------------------------------------------------------------- 内部

func _apply_movement_model(map_root: MapRoot) -> void:
	if player == null:
		return
	var res: Variant = player.get("resolver")
	if res == null:
		return
	while bool(res.call("has_override")):
		res.call("pop")
	var use_topdown := false
	if map_root.movement_model != null:
		res.call("push", map_root.movement_model)
		use_topdown = map_root.movement_model.is_free_vertical()
	elif map_root.topdown_mode:
		res.call("push", MovementModel.topdown_default())
		use_topdown = true
	if "half_extent" in player:
		player.set("half_extent", Vector2(10.0, 10.0) if use_topdown else Vector2(7.0, 18.0))

## 切图时重建碰撞集。碰撞体属于地图，所以换图必须换碰撞 —— 否则会撞到上一张图的墙。
func _apply_colliders(map_root: MapRoot) -> void:
	if player == null:
		return
	if player.get("collider_set") == null and not ("collider_set" in player):
		return
	var cs := ColliderSet.new()
	cs.build_from(map_root)
	player.set("collider_set", cs)

func _apply_camera_limits(map_root: MapRoot) -> void:
	if player == null:
		return
	var cam := player.get_node_or_null("Camera") as Camera2D
	if cam == null:
		return
	var r := map_root.camera_limits
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		# 第 0 章高树地图自动按 TreeSource.MAP_ENG 限位：仅留出一小段装饰路（~64px），不露死空与断头路尽头
		if TreeSource.MAP_ENG.has(map_root.map_id):
			var eng: Vector2i = TreeSource.MAP_ENG[map_root.map_id]
			var w := float(eng.x) * 12.0
			var h := float(eng.y) * 18.0
			const VIEW_W := 1280.0
			const VIEW_H := 720.0
			var left := -64.0
			var right := w + 64.0
			if right - left < VIEW_W:
				var pad := (VIEW_W - w) * 0.5
				left = -pad
				right = w + pad
			var top := 0.0 if h <= VIEW_H else -40.0
			var bottom := maxf(h, VIEW_H) if h <= VIEW_H else h + 40.0
			r = Rect2(left, top, right - left, bottom - top)
	if r.size.x > 0.0 and r.size.y > 0.0:
		cam.limit_left = int(round(r.position.x))
		cam.limit_top = int(round(r.position.y))
		cam.limit_right = int(round(r.end.x))
		cam.limit_bottom = int(round(r.end.y))
	else:
		cam.limit_left = -10000000
		cam.limit_top = -10000000
		cam.limit_right = 10000000
		cam.limit_bottom = 10000000
	cam.reset_smoothing()

func _fade_to(alpha: float, dur: float) -> void:
	if _fade == null:
		return
	if dur <= 0.0:
		_fade.color.a = alpha
		return
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, dur)
	await tw.finished