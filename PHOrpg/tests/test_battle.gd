@tool
extends McpTestSuite
## M3a 测试：理解判定、NPC 数据、战斗单位状态机。
## 同时也把第0关 13 个单位的血量口径钉在 Lv2-0 的汇总表上。

func suite_name() -> String:
	return "battle"

func _def(id: String, hp: float, ponder_step: float = 0.2) -> NPCDefinition:
	var d := NPCDefinition.new()
	d.id = id
	d.max_hp = hp
	d.attack_damage = 1.0
	d.ponder_step = ponder_step
	return d

# ---------------------------------------------------------------- 理解判定

func test_rule_gates_on_all_four_conditions() -> void:
	var r := UnderstandingRule.new()
	r.min_understanding = 0.6
	r.max_hp_ratio = 0.5
	# 物品不参与理解判定（设计定稿）：判定式只有 f(u, h)。
	r.required_understood = ["lim"]
	assert_false(r.is_satisfied(0.5, 0.4, ["lim"]), "理解进度不够")
	assert_false(r.is_satisfied(0.7, 0.6, ["lim"]), "血量太高")
	# **物品不能帮助理解**：判定式里没有 s 项 —— 手里有什么都不影响解锁
	assert_true(r.is_satisfied(0.7, 0.4, ["lim"]), "身上没有函数也照样能解锁")
	assert_false(r.is_satisfied(0.7, 0.4, []), "缺前置")
	assert_true(r.is_satisfied(0.7, 0.4, ["lim"]), "三个条件齐了才算满足")

func test_rule_default_allows_any_hp() -> void:
	var r := UnderstandingRule.new()
	r.min_understanding = 0.2
	assert_true(r.is_satisfied(0.2, 1.0, []), "max_hp_ratio 默认 1.0 = 不限血量")

# ---------------------------------------------------------------- 血量口径

func test_lv0_hp_table_matches_design() -> void:
	# 对照 Lv2-0 汇总表；i 取「4-5 次」的上界，融合体取「6-7 次」的上界
	var table := {
		"int_face": 1.0, "partial": 1.0,
		"lim": 3.0, "i": 5.0, "fusion": 7.0,
		"matrix": 3.0, "grad": 3.0, "epsdelta": 4.0, "contour": 4.0,
		"series": 2.0, "differential": 2.0, "remainder": 1.0, "product": 2.0,
	}
	for id in table:
		var d := _def(id, table[id])
		assert_eq(d.times_to_defeat(), int(table[id]), "%s 的暴算击杀次数应与 Lv2-0 一致" % id)

func test_ponders_needed_matches_rule() -> void:
	var d := _def("lim", 3.0, 0.2)
	var r := UnderstandingRule.new()
	r.min_understanding = 0.6
	d.understand_rule = r
	assert_eq(d.ponders_needed(), 3, "0.6 / 0.2 = 3 次寻思")

# ---------------------------------------------------------------- 战斗单位

func test_attack_reduces_hp_and_fires_defeated_once() -> void:
	var a := BattleActor.new(_def("lim", 3.0))
	var hits: Array = []
	a.defeated.connect(func(): hits.append(true))
	assert_eq(a.attack(), 1.0)
	assert_eq(a.hp, 2.0)
	assert_false(a.is_defeated())
	a.attack()
	a.attack()
	assert_true(a.is_defeated(), "3 次暴算后应被击破")
	assert_eq(hits.size(), 1, "defeated 只发一次")
	assert_eq(a.attack(), 0.0, "已击破不再掉血")

func test_ponder_accumulates_and_clamps_at_one() -> void:
	var a := BattleActor.new(_def("lim", 3.0, 0.25))
	assert_eq(a.ponder(), 1)
	assert_true(absf(a.understanding - 0.25) < 0.0001)
	a.ponder()
	a.ponder()
	a.ponder()
	a.ponder()
	assert_true(absf(a.understanding - 1.0) < 0.0001, "理解进度上限 1.0")

func test_ponder_line_follows_count_and_clamps_at_last() -> void:
	var d := _def("lim", 3.0)
	d.ponder_lines = ["一", "二", "三"]
	var a := BattleActor.new(d)
	assert_eq(a.ponder_line(), "一", "还没寻思时给第一句")
	a.ponder()
	assert_eq(a.ponder_line(), "一")
	a.ponder()
	assert_eq(a.ponder_line(), "二")
	a.ponder()
	assert_eq(a.ponder_line(), "三")
	a.ponder()
	assert_eq(a.ponder_line(), "三", "超出取最后一句，不越界")

func test_understand_requires_progress_and_prerequisite() -> void:
	var d := _def("i", 5.0)
	var r := UnderstandingRule.new()
	r.min_understanding = 0.5
	r.required_understood = ["lim"]
	d.understand_rule = r
	var a := BattleActor.new(d)
	assert_false(a.can_understand([]), "进度不够")
	a.ponder()
	a.ponder()
	a.ponder()
	assert_true(absf(a.understanding - 0.6) < 0.0001)
	assert_false(a.can_understand([]), "还没理解 lim")
	assert_true(a.can_understand(["lim"]), "条件齐了")

func test_phases_advance_with_hp() -> void:
	var d := _def("fusion", 7.0)
	var p1 := BattlePhase.new()
	p1.phase_id = "d"
	p1.hp_below = 1.0
	p1.lines = ["变化。"]
	var p2 := BattlePhase.new()
	p2.phase_id = "i"
	p2.hp_below = 0.6
	p2.lines = ["累积。"]
	var p3 := BattlePhase.new()
	p3.phase_id = "f"
	p3.hp_below = 0.3
	p3.lines = ["我们是互逆的。"]
	d.phases = [p1, p2, p3]

	var a := BattleActor.new(d)
	assert_eq(a.phase_index, 0)
	assert_eq(a.phase_line(), "变化。")
	a.attack()
	a.attack()
	a.attack()
	assert_eq(a.phase_index, 1, "血量降到 60% 以下应进阶段 2")
	assert_eq(a.phase_line(), "累积。")
	a.attack()
	a.attack()
	a.attack()
	assert_eq(a.phase_index, 2)
	assert_eq(a.phase_line(), "我们是互逆的。")

func test_reset_restores_initial_state() -> void:
	var a := BattleActor.new(_def("lim", 3.0))
	a.attack()
	a.ponder()
	a.reset()
	assert_eq(a.hp, 3.0)
	assert_eq(a.understanding, 0.0)
	assert_eq(a.ponder_count, 0)
	assert_eq(a.attack_count, 0)
	assert_eq(a.phase_index, 0)

func test_phases_advance_via_understanding_too() -> void:
	var d := _def("fusion", 6.5)
	var p1 := BattlePhase.new()
	p1.phase_id = "p1"
	p1.hp_below = 1.0
	var p2 := BattlePhase.new()
	p2.phase_id = "p2"
	p2.hp_below = 0.68
	p2.min_understanding = 0.35
	var p3 := BattlePhase.new()
	p3.phase_id = "p3"
	p3.hp_below = 0.35
	p3.min_understanding = 0.65
	d.phases = [p1, p2, p3]
	var a := BattleActor.new(d)
	assert_eq(a.phase_index, 0)
	a.ponder()
	assert_eq(a.phase_index, 0, "u=0.2 仍在阶段 1")
	a.ponder()
	assert_eq(a.phase_index, 1, "满血下 u=0.4 >= 0.35 应进阶段 2")
	a.ponder()
	a.ponder()
	assert_eq(a.phase_index, 2, "满血下 u=0.8 >= 0.65 应进阶段 3")
	assert_true(is_equal_approx(a.hp_ratio(), 1.0), "全程未暴算，血量应保持满血")
