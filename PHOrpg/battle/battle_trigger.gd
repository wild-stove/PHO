class_name BattleTrigger
extends TriggerArea
## 触发一场战斗的区域。和 Portal 一样是 §2.7 触发区域的特化 ——
## 触发区只报告「谁进来了」，接什么事件由地图决定，这里接的是「打一场」。
##
## **「这场打过了」必须从 Progress 推导，不能只靠内存里的 enabled**：
## 地图每次加载（走传送门、读档）都是全新实例，内存标记一律归零。
## 判定口径是「这个单位被解决过」—— 理解过或暴算击败过都算（用 Progress.resolution_of）。

signal battle_done(reason: int)

@export var definition: NPCDefinition
@export var fragment_positions: Array[Vector2] = []
## 开打后把自己关掉（同一张地图里不会连着触发第二次）
@export var one_shot: bool = true
## 已经解决过的单位不再触发 —— 地图重新加载后靠这个恢复状态
@export var skip_if_resolved: bool = true

## 判定「是否已解决」的来源。默认走 Progress 全局；测试可以注入。
var resolved_source: Callable = Callable()

var battle_layer: BattleLayer = null

func _ready() -> void:
	super()
	if battle_layer == null and is_inside_tree():
		battle_layer = get_tree().get_first_node_in_group("battle_layer") as BattleLayer
	if battle_layer == null and is_inside_tree():
		battle_layer = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
	if not triggered.is_connected(_on_triggered):
		triggered.connect(_on_triggered)
	sync_from_progress()

## 按全局进度恢复「这场打过了」的状态。地图加载后自动调用。
func sync_from_progress() -> void:
	if skip_if_resolved and is_resolved():
		enabled = false

func is_resolved() -> bool:
	if definition == null or definition.id == "":
		return false
	if resolved_source.is_valid():
		return bool(resolved_source.call(definition.id))
	return Progress.is_resolved(definition.id)

func _on_triggered(_agent: Node) -> void:
	if definition == null or battle_layer == null or battle_layer.is_active():
		return
	# 兜底：别的地方把 enabled 又打开了也不会重打
	if is_resolved():
		enabled = false
		return
	if not battle_layer.start_battle(definition, fragment_positions):
		return
	if one_shot:
		enabled = false
	if not battle_layer.battle_finished.is_connected(_on_battle_finished):
		battle_layer.battle_finished.connect(_on_battle_finished)

func _on_battle_finished(reason: int) -> void:
	battle_done.emit(reason)
