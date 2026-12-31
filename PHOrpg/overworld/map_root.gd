class_name MapRoot
extends Node2D
## 一张地图。地图 = 一个 PackedScene，根节点就是本类。
##
## 落点约定：子节点里 **名为 spawn id 的 Marker2D**（同时建议加入 map_spawn 组便于编辑）。
## 地图只引用 map_id，不拼路径字符串。

@export var map_id: String = ""
@export var default_spawn: String = "start"
@export var movement_model: MovementModel
## 设为 true 时（如第 1 关全章 Top-Down），若未单独指定 movement_model 则自动套用 MovementModel.topdown_default()
@export var topdown_mode: bool = false
## 可选摄像机边界（size > 0 时自动限制 Camera2D.limit_*，防止走到出入口时露边/露断头路）
@export var camera_limits: Rect2 = Rect2()
@export var transition_duration: float = 0.6

# ---------------------------------------------------------------- 落点

func spawn_point(spawn_id: String) -> Node2D:
	return _find_spawn(self, spawn_id)

func _find_spawn(node: Node, spawn_id: String) -> Node2D:
	for c in node.get_children():
		if c is Marker2D and String(c.name) == spawn_id:
			return c as Marker2D
		var r := _find_spawn(c, spawn_id)
		if r != null:
			return r
	return null

func spawn_ids() -> Array:
	var out: Array = []
	_collect_spawn_ids(self, out)
	return out

func _collect_spawn_ids(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Marker2D:
			out.append(String(c.name))
		_collect_spawn_ids(c, out)

# ---------------------------------------------------------------- 状态

func stateful_nodes() -> Array:
	var out: Array = []
	_collect_stateful(self, out)
	return out

func _collect_stateful(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is MapStateful:
			out.append(c)
		_collect_stateful(c, out)

## 地图**卸载前**调用一次：收集本图全部可存档状态。
func collect_state() -> Dictionary:
	var out := {}
	for child in stateful_nodes():
		var id: String = child.resolved_state_id(self)
		if out.has(id):
			push_error("MapRoot[%s]: state_id 重复 -> %s" % [map_id, id])
			continue
		out[id] = child.save_state()
	return out

## 地图**实例化后、玩家落地前**调用：把存过的状态发回去。
func deliver_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	for child in stateful_nodes():
		var id: String = child.resolved_state_id(self)
		if data.has(id):
			child.load_state(data[id])
