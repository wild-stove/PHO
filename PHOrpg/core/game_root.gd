extends Node2D
## 主场景根 —— 只做两件事：
##   1) 把 GameState 的模式栈翻译成「层可见性」
##   2) 提供 start_game()，由 FlowDirector 决定什么时候调（§2.10）
##
## 注意：这里**不再**在 _ready 里自动开地图。启动流程归 FlowDirector 管：
## 主界面 -> 片头 -> start_game() -> 开地图。

const GROUP := "mode_layer"

@export var start_map_id: String = "lv0_root"
@export var start_spawn: String = "start"

@onready var map_manager: Node = $MapManager

## 掉出地图下边缘 = 死（用户口径）。只在俯瞰模式判 —— 战斗层里玩家坐标是另一套。
@export var fall_margin: float = 48.0
var _fall_dead := false

func _ready() -> void:
	GameState.top_changed.connect(_on_top_changed)
	refresh()

func _process(delta: float) -> void:
	Progress.effects.tick(delta, Progress)
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p is AgentBody:
		(p as AgentBody).speed_scale = Progress.effects.speed_multiplier()
		_check_fall_death(p as Node2D)

func _on_top_changed(_from: int, _to: int) -> void:
	refresh()

## 按模式栈重算每层可见性。层动态加入后手动调一次即可。
func refresh() -> void:
	var active := {}
	for m in GameState.stack():
		active[m] = true
	for layer in get_tree().get_nodes_in_group(GROUP):
		if not (layer is CanvasItem):
			continue
		var m: Variant = layer.get_meta("mode", -1)
		if m is int and int(m) >= 0:
			(layer as CanvasItem).visible = active.has(int(m))

## 当前地图的下边缘（地图局部像素）。地图局部 y 从**上缘**往下数，工程高度 = MAP_ENG.y 格。
func map_bottom_y() -> float:
	var mm := get_tree().get_first_node_in_group("map_manager")
	if mm == null:
		return INF
	var id := String(mm.get("current_map_id"))
	if id == "" or not TreeSource.MAP_ENG.has(id):
		return INF
	return float((TreeSource.MAP_ENG[id] as Vector2i).y) * 18.0

func _check_fall_death(p: Node2D) -> void:
	if _fall_dead or not GameState.has_mode(GameState.Mode.OVERWORLD):
		return
	# 传送/切图期间**不判死**：这时旧图可能已释放、玩家还站在新图里，
	# 坐标与 current_map_id 短暂不一致，正是"踩传送门却掉下去摔死"的来源。
	var mm := get_tree().get_first_node_in_group("map_manager")
	if mm != null and mm.has_method("is_switching") and bool(mm.call("is_switching")):
		return
	if mm != null and mm.get("current_map") == null:
		return
	var bottom := map_bottom_y()
	if bottom == INF or p.global_position.y <= bottom + fall_margin:
		return
	_fall_dead = true
	Progress.player_hp = 0.0
	var fd := _find_flow_director()
	if fd == null:
		push_warning("GameRoot: 掉出地图下边缘，但找不到 FlowDirector")
		return
	fd.call("set_game_visible", false)
	fd.call("play_death")

func _find_flow_director() -> Node:
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n.get_script() != null and String(n.get_script().get_global_name()) == "FlowDirector":
			return n
	return null

## 开始（或读档后重新开始）游戏。可重复调用。
func start_game() -> void:
	_fall_dead = false
	if not GameState.has_mode(GameState.Mode.OVERWORLD):
		GameState.push_mode(GameState.Mode.OVERWORLD)
	refresh()
	_open_start_map()
	_restore_player_position()

## 读档回到存档那一刻的精确位置。没存过位置（老存档 / 新游戏）就留在 spawn 点。
func _restore_player_position() -> void:
	if not Progress.has_last_pos:
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	p.global_position = Progress.last_pos
	p.set("velocity", Vector2.ZERO)

func _open_start_map() -> void:
	if map_manager == null:
		push_warning("GameRoot: 没有 MapManager 子节点，跳过起始地图")
		return
	var map_id := start_map_id
	var spawn := start_spawn
	if Progress.last_map != "":
		map_id = Progress.last_map
		spawn = Progress.last_spawn
	map_manager.call("goto", map_id, spawn, null, 0.0)
