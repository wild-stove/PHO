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

func _ready() -> void:
	GameState.top_changed.connect(_on_top_changed)
	refresh()

func _process(delta: float) -> void:
	Progress.effects.tick(delta, Progress)
	var p := get_tree().get_first_node_in_group("player")
	if p != null and p is AgentBody:
		(p as AgentBody).speed_scale = Progress.effects.speed_multiplier()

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

## 开始（或读档后重新开始）游戏。可重复调用。
func start_game() -> void:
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
