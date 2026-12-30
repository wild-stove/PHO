class_name BattleTrigger
extends TriggerArea
## 触发一场战斗的区域。和 Portal 一样是 §2.7 触发区域的特化 ——
## 触发区只报告「谁进来了」，接什么事件由地图决定，这里接的是「打一场」。
##
## **「这场打过了」必须从 Progress 推导，不能只靠内存里的 enabled**：
## 地图每次加载（走传送门、读档）都是全新实例，内存标记一律归零。
## 判定口径是「这个单位被解决过」—— 理解过或暴算击败过都算（用 Progress.resolution_of）。

signal battle_done(reason: int)

## **战斗对象**（优先）。状态挂在它身上：同一角色可以有多场战斗、各自独立。
@export var battle: BattleDefinition
## 兼容旧场景：没有 battle 时退回"按角色"的老口径（键是 npc_id）。
@export var definition: NPCDefinition
@export var fragment_positions: Array[Vector2] = []
## 开打后把自己关掉（同一张地图里不会连着触发第二次）
@export var one_shot: bool = true
## 已经解决过的单位不再触发 —— 地图重新加载后靠这个恢复状态
@export var skip_if_resolved: bool = true
@export var show_visual: bool = true
@export var visual_offset: Vector2 = Vector2.ZERO

## 判定「是否已解决」的来源。默认走 Progress 全局；测试可以注入。
var resolved_source: Callable = Callable()

var battle_layer: BattleLayer = null
var _visual: NpcVisual = null

func _ready() -> void:
	super()
	if battle_layer == null and is_inside_tree():
		battle_layer = get_tree().get_first_node_in_group("battle_layer") as BattleLayer
	if battle_layer == null and is_inside_tree():
		battle_layer = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
	if not triggered.is_connected(_on_triggered):
		triggered.connect(_on_triggered)
	sync_from_progress()
	_sync_visual()

func is_understood_npc() -> bool:
	var u := unit()
	if u == null or u.id == "":
		return false
	return Progress.is_understood(u.id)

func _sync_visual() -> void:
	var u := unit()
	var understood_stay := is_understood_npc()
	if not show_visual or u == null or u.id == "" or (not enabled and not understood_stay):
		if _visual != null and is_instance_valid(_visual):
			_visual.visible = false
		return
	if _visual == null or not is_instance_valid(_visual):
		_visual = get_node_or_null("NpcVisual") as NpcVisual
	if _visual == null:
		_visual = NpcVisual.new()
		_visual.name = "NpcVisual"
		add_child(_visual)
	_visual.npc_id = u.id
	_visual.peaceful = understood_stay
	_visual.z_index = 5
	_visual.scale_factor = 0.68
	if visual_offset != Vector2.ZERO:
		_visual.position = visual_offset
	else:
		_visual.position = Vector2(0.0, size.y * 0.5 - 72.0)
	_visual.visible = true

## 按全局进度恢复「这场打过了」的状态。地图加载后自动调用。
func sync_from_progress() -> void:
	if not skip_if_resolved:
		return
	if battle != null:
		# 新口径：状态在**战斗对象**上
		if Progress.is_battle_done(state_key()):
			enabled = false
		_sync_visual()
		return
	if is_resolved():
		# 老口径：状态在**角色**上
		enabled = false
	_sync_visual()

## 状态键：优先战斗对象自己的 id
func state_key() -> String:
	if battle != null and battle.id != "":
		return battle.id
	return definition.id if definition != null else ""

## 这一场打的是谁（角色数据）
func unit() -> NPCDefinition:
	if battle != null and battle.npc != null:
		return battle.npc
	return definition

## 碎片落点：战斗对象优先
func fragments() -> Array:
	if battle != null and not battle.fragment_positions.is_empty():
		return battle.fragment_positions
	return fragment_positions

func is_resolved() -> bool:
	if definition == null or definition.id == "":
		return false
	if resolved_source.is_valid():
		return bool(resolved_source.call(definition.id))
	return Progress.is_resolved(definition.id)

const PRE_BATTLE_STORIES := {
	"int_face": "lv0_int_face_tutorial",
	"lim": "lv0_lim_pre",
	"i": "lv0_i_pre",
}

const POST_BATTLE_LINES := {
	"int_face": [
		"* ∫面 消失的地方，掉下来一个小小的 +C。",
		"* 它看了你一眼，跑向了树根。",
		"* 越往高处，有些符号不是一次就能琢磨透的——需要多寻思几回，直到「理解」亮起。",
	],
	"partial": [
		"* ∂面 碎掉的地方，什么常数也没有留下。",
	],
}

func _on_triggered(_agent: Node) -> void:
	if unit() == null or battle_layer == null or battle_layer.is_active():
		return
	# 兜底：别的地方把 enabled 又打开了也不会重打
	if battle != null:
		if Progress.is_battle_done(state_key()):
			enabled = false
			return
	elif is_resolved():
		enabled = false
		return
	var u := unit()
	var live_scene := battle_layer.get_parent() != null and battle_layer.get_parent().get_node_or_null("MapLayer") != null
	var started := false
	if live_scene and PRE_BATTLE_STORIES.has(u.id) and battle_layer.has_method("start_story"):
		started = bool(battle_layer.call("start_story", String(PRE_BATTLE_STORIES[u.id]), u))
	else:
		started = battle_layer.start_battle(u, fragments())
	if not started:
		return
	if one_shot:
		enabled = false
	if not battle_layer.battle_finished.is_connected(_on_battle_finished):
		battle_layer.battle_finished.connect(_on_battle_finished)

func _on_battle_finished(reason: int) -> void:
	# 只响应自己发起的那一场 —— 立刻解绑，免得同图其它战斗结束时误把自己标成已打过
	if battle_layer != null and battle_layer.battle_finished.is_connected(_on_battle_finished):
		battle_layer.battle_finished.disconnect(_on_battle_finished)
	# 赢了才算"这场打过了"；被击败（读档重来）仍然保持可再触发
	# 理解解决的大世界 NPC 不消失（保留并切为和平态），暴算击败则消失
	if reason != BattleSession.Reason.PLAYER_DEFEATED:
		Progress.mark_battle_done(state_key())
		_sync_visual()
		var u := unit()
		if u != null and POST_BATTLE_LINES.has(u.id) and is_inside_tree():
			var bar := get_tree().get_first_node_in_group("world_cmd_bar")
			if bar != null and bar.has_method("show_lines"):
				bar.call("show_lines", "旁白", POST_BATTLE_LINES[u.id])
	battle_done.emit(reason)
