class_name BattleTrigger
extends TriggerArea
## 触发一场战斗的区域。和 Portal 一样是 §2.7 触发区域的特化 ——
## 触发区只报告「谁进来了」，接什么事件由地图决定，这里接的是「打一场」。
##
## 默认一次性：开打后把自己 enabled 关掉（运行时可改），原地留一个空掉的空间。

signal battle_done(reason: int)

@export var definition: NPCDefinition
@export var fragment_positions: Array[Vector2] = []
@export var one_shot: bool = true

var battle_layer: BattleLayer = null

func _ready() -> void:
	super()
	if battle_layer == null and is_inside_tree():
		battle_layer = get_tree().get_first_node_in_group("battle_layer") as BattleLayer
	if battle_layer == null and is_inside_tree():
		battle_layer = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
	if not triggered.is_connected(_on_triggered):
		triggered.connect(_on_triggered)

func _on_triggered(_agent: Node) -> void:
	if definition == null or battle_layer == null or battle_layer.is_active():
		return
	if not battle_layer.start_battle(definition, fragment_positions):
		return
	if one_shot:
		enabled = false
	if not battle_layer.battle_finished.is_connected(_on_battle_finished):
		battle_layer.battle_finished.connect(_on_battle_finished)

func _on_battle_finished(reason: int) -> void:
	battle_done.emit(reason)
