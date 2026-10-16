@tool
extends McpTestSuite
## 战斗对象的**状态**必须独立于角色的**事实**（用户口径：状态挂战斗对象上）：
##   * 「这场打过了」    -> Progress.battles_done，键 = BattleDefinition.id
##   * 「角色被理解/暴算」-> Progress.understood/defeated，键 = npc_id
## 同一个角色放两场战斗，状态互不串 —— 这是"战斗对象可扩展"的地基。
func suite_name() -> String:
	return "battle_def"

func test_battle_object_has_own_key_and_npc() -> void:
	var bd = load("res://data/battle/teach_int_delta.tres")
	assert_true(bd != null, "战斗对象加载失败")
	assert_eq(String(bd.id), "teach_int_delta", "战斗对象的 id")
	assert_true(bd.npc != null, "战斗对象要指向角色定义")
	assert_ne(String(bd.npc.id), String(bd.id), "状态键不能等于角色 id，否则又串回角色上了")

func test_battle_state_is_separate_from_character_state() -> void:
	var bd = load("res://data/battle/teach_int_delta.tres")
	var t := BattleTrigger.new()
	t.definition = bd.npc
	t.battle = bd
	t.skip_if_resolved = true
	assert_eq(t.state_key(), String(bd.id), "有战斗对象时状态键用战斗 id")
	Progress.mark_battle_done(String(bd.id))
	t.sync_from_progress()
	assert_false(t.enabled, "这场打过了 -> 触发区失效")
	assert_false(Progress.is_resolved(String(bd.npc.id)), "角色事实不该被战斗状态改动")
	Progress.battles_done.erase(String(bd.id))
	t.free()

func test_falls_back_to_npc_key_without_battle_object() -> void:
	var npc = load("res://data/npc/teach_int_delta.tres")
	var t := BattleTrigger.new()
	t.definition = npc
	t.battle = null
	assert_eq(t.state_key(), String(npc.id), "没有战斗对象时退回按角色（老场景兼容）")
	t.free()

func test_battle_state_survives_save_round_trip() -> void:
	Progress.mark_battle_done("unit_test_battle")
	var d := Progress.to_dict()
	Progress.battles_done.clear()
	assert_false(Progress.is_battle_done("unit_test_battle"), "清掉后应为未打过")
	Progress.from_dict(d)
	assert_true(Progress.is_battle_done("unit_test_battle"), "战斗状态要进存档并能恢复")
	Progress.battles_done.erase("unit_test_battle")
