@tool
extends McpTestSuite
## 战斗对象的**状态**必须独立于角色的**事实**（用户口径：状态挂战斗对象上）：
##   * 「这场打过了」    -> Progress.battles_done，键 = BattleDefinition.id
##   * 「角色被理解/暴算」-> Progress.understood/defeated，键 = npc_id
## 这里只测**纯逻辑**（不碰 autoload Progress —— 编辑器里它是 placeholder，方法调不了）；
## 涉及 Progress 的存储/存档/失效判定放在真引擎探针 ⟨tools/probe_battle_state.gd⟩。
func suite_name() -> String:
	return "battle_def"

func _bd() -> BattleDefinition:
	return load("res://data/battle/lv0_mid_teach.tres") as BattleDefinition

func test_battle_object_has_own_key_and_npc() -> void:
	var bd := _bd()
	assert_true(bd != null, "战斗对象加载失败")
	assert_eq(String(bd.id), "lv0_mid_teach", "战斗对象自己的 id（= 状态键）")
	assert_true(bd.npc != null, "战斗对象要指向角色定义")
	assert_ne(String(bd.npc.id), String(bd.id), "状态键不能等于角色 id，否则又串回角色上了")

func test_state_key_and_unit_prefer_the_battle_object() -> void:
	var bd := _bd()
	var npc: NPCDefinition = load("res://data/npc/teach_int_delta.tres")
	var t := BattleTrigger.new()
	t.battle = bd
	t.definition = npc
	assert_eq(t.state_key(), String(bd.id), "有战斗对象时，状态键用战斗 id")
	assert_eq(t.unit(), bd.npc, "打的是战斗对象指定的角色")
	bd.fragment_positions = [Vector2(1, 2), Vector2(3, 4)] as Array[Vector2]
	assert_eq(t.fragments(), bd.fragment_positions, "碎片落点也在战斗对象上")
	bd.fragment_positions = [] as Array[Vector2]
	t.free()

func test_falls_back_to_npc_key_without_battle_object() -> void:
	var npc: NPCDefinition = load("res://data/npc/teach_int_delta.tres")
	var t := BattleTrigger.new()
	t.definition = npc
	t.battle = null
	assert_eq(t.state_key(), String(npc.id), "没有战斗对象时退回按角色（老场景兼容）")
	assert_eq(t.unit(), npc, "退回时打的就是这个角色")
	t.free()

func test_same_npc_in_two_battles_gets_two_keys() -> void:
	var npc: NPCDefinition = load("res://data/npc/teach_int_delta.tres")
	var a := BattleTrigger.new()
	var b := BattleTrigger.new()
	var ba := BattleDefinition.new()
	ba.id = "battle_a"
	ba.npc = npc
	var bb := BattleDefinition.new()
	bb.id = "battle_b"
	bb.npc = npc
	a.battle = ba
	b.battle = bb
	assert_eq(a.unit(), b.unit(), "同一角色")
	assert_ne(a.state_key(), b.state_key(), "但是两场战斗的状态键必须不同 —— 这是「可扩展」的核心")
	a.free()
	b.free()
