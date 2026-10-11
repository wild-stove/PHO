class_name ActionFragment
extends RefCounted
## 行动碎片：战场里漂浮的字符。玩家走到它上面即拾取，菜单弹出、弹幕定格。
##
## 由 BattleSession 持有；位置与半径都是数据，方便以后做成缓慢漂移或运行时改位置。

var index: int = 0
var pos: Vector2 = Vector2.ZERO
var ch: String = "#"
var radius: float = 14.0
var taken: bool = false

func _init(p_index: int = 0, p_pos: Vector2 = Vector2.ZERO, p_ch: String = "#") -> void:
	index = p_index
	pos = p_pos
	ch = p_ch

func contains(point: Vector2) -> bool:
	if taken:
		return false
	return point.distance_squared_to(pos) <= radius * radius

func take() -> void:
	taken = true
