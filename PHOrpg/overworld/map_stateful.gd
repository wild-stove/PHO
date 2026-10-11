class_name MapStateful
extends Node
## 可存档状态契约。地图内的节点继承它，就能把自己的状态写进存档。
##
## 状态粒度是**节点**而不是地图：同一张图里"被摘掉的果实"要留、"刚刷出来的随机小怪"不该留。
## 没继承本类的节点天然无状态（装饰、临时生成物），不需要额外的 opt-out 开关。

## 稳定标识。留空则用相对地图根的节点路径。
## 显式写更抗重构（重命名节点不丢状态）；同图内重复会在收集时报错。
@export var state_id: String = ""

## 返回要写进存档的事实（只记事实，不记表现）。
func save_state() -> Dictionary:
	return {}

func load_state(_data: Dictionary) -> void:
	pass

func resolved_state_id(map_root: Node) -> String:
	if state_id != "":
		return state_id
	return String(map_root.get_path_to(self))
