class_name Lv1NoetherTrigger
extends InspectPoint
## 第 1 关隐藏线关底「圆形门」终章控制器：
## 步入圆心按 [E] -> 诺特定理 3 阶段对称 BOSS 战（noether.tres）-> 假 BOSS a 自行崩溃 1 击碎裂（fake_a.tres）
## -> Σ 升起三句台词 -> 圆心原地开启第 2 章青光出口！

const NOETHER_PATH := "res://data/npc/noether.tres"
const FAKE_A_PATH := "res://data/npc/fake_a.tres"

var _battle_layer: BattleLayer = null
var _stage: int = 0  # 0=idle, 1=fighting noether, 2=fighting fake_a

func _ready() -> void:
	super()
	if Progress.is_resolved("fake_a") or Progress.is_battle_done("lv1_fake_a"):
		_unlock_center_exit()

func _get_battle_layer() -> BattleLayer:
	if _battle_layer == null or not is_instance_valid(_battle_layer):
		_battle_layer = get_tree().get_first_node_in_group("battle_layer") as BattleLayer
	if _battle_layer == null:
		_battle_layer = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
	return _battle_layer

func _activate() -> void:
	var bl := _get_battle_layer()
	if Progress.is_resolved("fake_a") or Progress.is_battle_done("lv1_fake_a"):
		_unlock_center_exit()
		if bl != null:
			bl.start_story("lv1_chapter_clear_hidden")
			return
		super._activate()
		return
	if bl == null:
		super._activate()
		return
	if not bl.battle_finished.is_connected(_on_battle_finished):
		bl.battle_finished.connect(_on_battle_finished)
	if not bl.story_finished.is_connected(_on_story_finished):
		bl.story_finished.connect(_on_story_finished)
	if Progress.is_resolved("noether") or Progress.is_battle_done("lv1_noether"):
		_stage = 2
		var fa_def := load(FAKE_A_PATH) as NPCDefinition
		bl.start_story("lv1_fake_a_intro", fa_def)
	else:
		_stage = 1
		var noether_def := load(NOETHER_PATH) as NPCDefinition
		bl.start_story("lv1_noether_finale", noether_def)

func _on_battle_finished(reason: int) -> void:
	if _stage == 0:
		return
	if reason == BattleSession.Reason.PLAYER_DEFEATED:
		_stage = 0
		return
	var bl := _get_battle_layer()
	if _stage == 1:
		Progress.mark_battle_done("lv1_noether")
		Progress.lock_lv1_route("hidden")
		_stage = 2
		if bl != null:
			var fa_def := load(FAKE_A_PATH) as NPCDefinition
			bl.start_story("lv1_fake_a_intro", fa_def)
	elif _stage == 2:
		_stage = 0
		Progress.mark_battle_done("lv1_fake_a")
		Progress.lock_lv1_route("hidden")
		if bl != null:
			bl.start_story("lv1_fake_a_outro")
		else:
			_unlock_center_exit()

func _on_story_finished(sid: String) -> void:
	if sid == "lv1_fake_a_outro":
		_unlock_center_exit()

func _unlock_center_exit() -> void:
	var parent_n := get_parent()
	if parent_n != null:
		var scen := parent_n.get_node_or_null("Scenery")
		if scen != null and scen.has_method("set_center_exit_open"):
			scen.call("set_center_exit_open", true)
	speaker = "圆心出口"
	prompt = "[E] 观测圆心"
	lines = PackedStringArray(["（占位文案）圆心已开启第 2 章出口。"])
