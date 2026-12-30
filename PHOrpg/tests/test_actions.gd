@tool
extends McpTestSuite
## M3 修正批测试：暴算时序小游戏、寻思对话选择、回忆物品、托拽夹取。

func suite_name() -> String:
	return "actions"

func _def() -> NPCDefinition:
	var d := NPCDefinition.new()
	d.id = "int_face"
	d.display_name = "∫"
	d.max_hp = 1.0
	d.attack_damage = 1.0
	d.ponder_step = 0.2
	d.ponder_options = ["错", "对"]
	d.ponder_correct = 1
	d.attack_sequence = ["confirm", "move_up"]
	d.attack_beat = 0.75
	d.attack_window = 0.25
	d.ponder_lines = ["你懂了。"]
	d.outro_lines = ["你懂了。"]
	var r := UnderstandingRule.new()
	r.min_understanding = 0.2
	d.understand_rule = r
	return d

func _session() -> BattleSession:
	var s := BattleSession.new(_def(), [Vector2(50.0, 0.0), Vector2(120.0, 0.0)])
	s.start()
	return s

func _menu(s: BattleSession) -> WindowsMenu:
	var m := track(WindowsMenu.new()) as WindowsMenu
	m.open(s)
	return m

# ---------------------------------------------------------------- 行动结果

func test_attack_damage_scales_with_accuracy() -> void:
	var s := _session()
	s.enemy.definition.max_hp = 10.0
	s.enemy.reset()
	var out := s.perform(BattleSession.Action.ATTACK, {"accuracy": 0.5})
	assert_true(absf(float(out["damage"]) - 0.5) < 0.001, "半准度应当是半伤")
	assert_true(absf(s.enemy.hp - 9.5) < 0.001)
	assert_false(bool(out["ended"]))

func test_full_accuracy_kills_one_hp_enemy() -> void:
	var s := _session()
	var out := s.perform(BattleSession.Action.ATTACK, {"accuracy": 1.0})
	assert_true(s.enemy.is_defeated())
	assert_true(bool(out["ended"]))
	assert_eq(int(out["reason"]), BattleSession.Reason.ENEMY_DEFEATED)

func test_ponder_wrong_choice_does_not_advance() -> void:
	var s := _session()
	var out := s.perform(BattleSession.Action.PONDER, {"choice": 0})
	assert_false(bool(out["correct"]))
	assert_true(absf(s.enemy.understanding) < 0.0001, "选错不该涨理解")

func test_ponder_correct_choice_advances() -> void:
	var s := _session()
	var out := s.perform(BattleSession.Action.PONDER, {"choice": 1})
	assert_true(bool(out["correct"]))
	assert_true(absf(s.enemy.understanding - 0.2) < 0.0001)

func test_recall_with_item_id() -> void:
	var s := _session()
	var bag1 := Inventory.new()
	bag1.add("lim")
	s.inventory = bag1
	var out := s.perform(BattleSession.Action.RECALL, {"item": "lim"})
	assert_true(String(out["line"]).contains("lim"))
	assert_false(bool(out["used"]), "装备不能当消耗品用掉")

func test_recall_consumable_applies_effect_and_attack_bonus() -> void:
	var s := _session()
	s.enemy.definition.max_hp = 10.0
	s.enemy.reset()
	var fx := PlayerEffects.new()
	var bag := Inventory.new()
	bag.add("frag_remainder", 1)
	s.inventory = bag
	s.effects = fx
	var r := s.perform(BattleSession.Action.RECALL, {"item": "frag_remainder"})
	assert_true(bool(r["used"]), "余项碎片应在战斗回忆中消耗")
	assert_false(bag.has("frag_remainder"), "用完后应从背包移除")
	var a := s.perform(BattleSession.Action.ATTACK, {"accuracy": 1.0})
	assert_true(float(a["bonus"]) > 0.0, "暴算应消费余项碎片加成")
	assert_true(float(a["damage"]) > s.enemy.definition.attack_damage, "总伤害应大于基础伤害")
	assert_true(is_zero_approx(fx.peek_attack_bonus()), "一次性加成消费后应清零")

# ---------------------------------------------------------------- 多层窗口

func test_root_attack_enters_subpage_when_sequence_exists() -> void:
	var m := _menu(_session())
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append([a, p]))
	m.cursor = WindowsMenu.IDX_ATTACK
	m.confirm_current()
	assert_eq(m.page, WindowsMenu.Page.ATTACK, "配置了时序时应进入小游戏页")
	assert_eq(got.size(), 0, "进入子页时不该直接出结果")

func test_root_attack_resolves_directly_without_sequence() -> void:
	var d := _def()
	d.attack_sequence = []
	var s := BattleSession.new(d, [Vector2(50.0, 0.0)])
	s.start()
	var m := _menu(s)
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append([a, p]))
	m.cursor = WindowsMenu.IDX_ATTACK
	m.confirm_current()
	assert_eq(got.size(), 1, "没配置时序就直接结算")
	assert_true(absf(float((got[0][1] as Dictionary)["accuracy"]) - 1.0) < 0.001)

func test_attack_timing_scores() -> void:
	var m := _menu(_session())
	m.set_page(WindowsMenu.Page.ATTACK)
	# 第 1 根标尺在 LEAD_IN 时到达靶线 L（命中极窄中心超高伤害区 1.65×）
	m.advance_beat(WindowsMenu.LEAD_IN)
	var s1 := m.feed_attack_key("confirm")
	assert_true(absf(s1 - 1.65) < 0.001, "靶线 L 极窄中心精确命中应得超高伤害 1.65")
	# 第 2 根标尺在 LEAD_IN + beat 时到达靶线 L
	m.advance_beat(0.75)
	var s2 := m.feed_attack_key("confirm")
	assert_true(s2 > 1.5, "第二根标尺精准命中应触发超高伤害区")
	assert_true(m.is_attack_done())
	assert_true(m.attack_accuracy() > 1.5)

func test_attack_non_confirm_or_too_early_ignored() -> void:
	var m := _menu(_session())
	m.set_page(WindowsMenu.Page.ATTACK)
	# 开局距离靶线过远时误触确认键应忽略（返回 -1，不白扣分）
	assert_true(m.feed_attack_key("confirm") < 0.0, "离靶线过远时的误触应忽略")
	assert_eq(m.attack_step(), 0, "忽略误触不应消耗段数")
	# 非确认键不应触发判定（单键方案）
	m.advance_beat(WindowsMenu.LEAD_IN)
	assert_true(m.feed_attack_key("move_up") < 0.0, "单键方案下方向键不参与暴算判定")
	assert_eq(m.attack_step(), 0)

func test_attack_missed_beat_scores_zero() -> void:
	var m := _menu(_session())
	m.set_page(WindowsMenu.Page.ATTACK)
	# 跳过第一根标尺的判定窗（LEAD_IN + window * 1.15 以上）
	m.advance_beat(WindowsMenu.LEAD_IN + 0.25 * 1.3)
	assert_eq(m.attack_step(), 1, "第一根标尺滑过判定窗后应自动记漏拍")
	assert_true(absf(m.attack_accuracy()) < 0.001, "漏拍应 0 分")

func test_attack_gradient_tiers() -> void:
	var m := _menu(_session())
	m.set_page(WindowsMenu.Page.ATTACK)
	# 偏离 0.14s（在 GOOD 绿区 win*0.30..win*0.85 内）
	m.advance_beat(WindowsMenu.LEAD_IN - 0.14)
	var s_good := m.feed_attack_key("confirm")
	assert_true(s_good >= 0.65 and s_good <= 0.95, "绿区收敛应给 0.65~0.95 梯度分，实得 %s" % s_good)
	# 第二根偏离 0.28s（在 GRAZE 外围区 win*0.85..win*1.45 内）
	m.advance_beat(0.75 + 0.14 - 0.28)
	var s_graze := m.feed_attack_key("confirm")
	assert_true(s_graze >= 0.30 and s_graze <= 0.56, "外围近似应给 0.30~0.55 梯度分，实得 %s" % s_graze)
	assert_true(m.is_attack_done())

func test_ponder_page_lists_options_and_resolves() -> void:
	var m := _menu(_session())
	m.set_page(WindowsMenu.Page.PONDER)
	assert_eq(m.row_count(), 3, "两个选项 + 一行返回")
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append([a, p]))
	m.cursor = 1
	m.confirm_current()
	assert_eq(got.size(), 1)
	assert_eq(int(got[0][0]), BattleSession.Action.PONDER)
	assert_eq(int((got[0][1] as Dictionary)["choice"]), 1)

func test_recall_page_lists_items_and_resolves() -> void:
	var s := _session()
	var bag2 := Inventory.new()
	bag2.add("lim")
	bag2.add("i")
	s.inventory = bag2
	var m := _menu(s)
	m.set_page(WindowsMenu.Page.RECALL)
	assert_eq(m.row_count(), 3, "两个函数 + 一行返回")
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append([a, p]))
	m.cursor = 1
	m.confirm_current()
	assert_eq(String((got[0][1] as Dictionary)["item"]), "lim", "背包按 id 排序：cursor 1 是 lim")

func _five_item_menu() -> Array:
	var s := _session()
	var bag := Inventory.new()
	for id in ["lim", "i", "matrix", "grad", "epsdelta"]:
		bag.add(id)
	s.inventory = bag
	var m := _menu(s)
	m.set_page(WindowsMenu.Page.RECALL)
	return [m, s]

func test_turning_only_affects_the_recall_page() -> void:
	var s := _session()
	var m := _menu(s)
	m.set_page(WindowsMenu.Page.PONDER)
	m.turn_bag_page(1)
	assert_eq(m.bag_page, 0, "别的页面上左右键不该动背包页码")

func test_recall_page_pages_at_four_rows() -> void:
	var made := _five_item_menu()
	var m = made[0]
	assert_eq(m.bag_page_count(), 2)
	assert_eq(m.bag_rows().size(), 4, "第一页四行")
	assert_eq(m.row_count(), 5, "四行 + 一行返回")
	m.move_cursor(1); m.move_cursor(1); m.move_cursor(1)
	assert_eq(m.cursor, 3, "光标到本页最后一行")
	m.move_cursor(1)
	assert_eq(m.bag_page, 0, "上下键**不翻页**（它是左右键的事）")
	m.turn_bag_page(1)
	assert_eq(m.bag_page, 1, "右翻页")
	assert_eq(m.bag_rows().size(), 1, "第二页只剩一件")
	assert_eq(m.row_count(), 2, "一行 + 返回")

func test_recall_page_goes_back_a_page() -> void:
	var made := _five_item_menu()
	var m = made[0]
	m.bag_page = 1
	m.cursor = 0
	m.turn_bag_page(-1)
	assert_eq(m.bag_page, 0, "左翻页")
	assert_eq(m.cursor, 0, "光标夹在合法范围内")
	assert_eq(m.bag_rows().size(), 4)

func test_bag_page_turn_stops_at_the_edges() -> void:
	var made := _five_item_menu()
	var m = made[0]
	m.turn_bag_page(-1)
	assert_eq(m.bag_page, 0, "已经在首页就不动")
	m.turn_bag_page(1)
	m.turn_bag_page(1)
	assert_eq(m.bag_page, 1, "已经在末页也不动")

func test_battle_menu_rows_use_the_shared_format() -> void:
	var made := _five_item_menu()
	var m = made[0]
	var text := String(m.list_items()[0])
	assert_true(text.contains("容量"), "装备行要带容量占用，实得 " + text)
	assert_true(text.contains("×1"), "还要带数量，实得 " + text)
	assert_eq(text, BagView.row_text(m.bag_rows()[0]), "战斗内外本来就是同一段代码")

func test_recall_confirm_uses_the_page_local_row() -> void:
	var made := _five_item_menu()
	var m = made[0]
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append([a, p]))
	m.bag_page = 1
	m.cursor = 0
	m.confirm_current()
	assert_eq(String((got[0][1] as Dictionary)["item"]), "matrix", "第二页第一件是 matrix（按 id 排序）")

func test_understand_resolves_immediately() -> void:
	var s := _session()
	s.enemy.understanding = 0.5
	var m := _menu(s)
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append(a))
	m.cursor = WindowsMenu.IDX_UNDERSTAND
	m.confirm_current()
	assert_eq(got.size(), 1)
	assert_eq(int(got[0]), BattleSession.Action.UNDERSTAND)

func test_back_to_root_from_subpage() -> void:
	var m := _menu(_session())
	m.set_page(WindowsMenu.Page.PONDER)
	m.back_to_root()
	assert_eq(m.page, WindowsMenu.Page.ROOT)

# ---------------------------------------------------------------- 拖拽范围

func test_drag_clamp_keeps_window_on_screen() -> void:
	var m := _menu(_session())
	var vp := Vector2(1280.0, 720.0)
	m.position = Vector2(-99999.0, -99999.0)
	m.clamp_to(vp)
	assert_true(m.position.x >= WindowsMenu.KEEP_X - m.scaled_size().x - 0.001, "不能把整窗拖出左边")
	assert_true(m.position.y >= -0.001, "标题栏不能拖出上边")
	m.position = Vector2(99999.0, 99999.0)
	m.clamp_to(vp)
	assert_true(m.position.x <= vp.x - WindowsMenu.KEEP_X + 0.001, "不能把整窗拖出右边")
	assert_true(m.position.y <= vp.y - WindowsMenu.KEEP_Y + 0.001, "标题栏不能拖出下边")
# ---------------------------------------------------------------- 返回行 / 背包 / 缩放

func test_recall_page_opens_even_with_empty_backpack() -> void:
	var m := _menu(_session())
	m.cursor = WindowsMenu.IDX_RECALL
	m.confirm_current()
	assert_eq(m.page, WindowsMenu.Page.RECALL, "空背包也必须能打开")
	assert_eq(m.row_count(), 2, "占位行 + 返回行")
	assert_false(m.row_enabled(0), "空背包的占位行不可选")
	assert_true(m.row_enabled(1), "返回行永远可选")
	assert_eq(m.row_label(0), WindowsMenu.EMPTY_LABEL)
	assert_eq(m.row_label(1), WindowsMenu.BACK_LABEL)

func test_every_subpage_has_a_back_row() -> void:
	var m := _menu(_session())
	for p in [WindowsMenu.Page.ATTACK, WindowsMenu.Page.PONDER, WindowsMenu.Page.RECALL]:
		m.set_page(p)
		var last := m.row_count() - 1
		assert_true(m.is_back_row(last), "子页最后一行应当是返回")
		assert_true(m.row_enabled(last))
		assert_eq(m.row_label(last), WindowsMenu.BACK_LABEL)

func test_back_row_returns_to_root() -> void:
	var m := _menu(_session())
	m.set_page(WindowsMenu.Page.PONDER)
	m.cursor = m.row_count() - 1
	m.confirm_current()
	assert_eq(m.page, WindowsMenu.Page.ROOT, "点返回应回到上一层")

func test_menu_opens_at_native_hd_scale() -> void:
	var m := _menu(_session())
	assert_true(absf(m.scale.x - WindowsMenu.OPEN_SCALE) < 0.001, "行动菜单应按原生高清倍率打开")
	assert_true(absf(m.scale.y - WindowsMenu.OPEN_SCALE) < 0.001)
	assert_true(absf(WindowsMenu.OPEN_SCALE - 1.0) < 0.001)
	assert_true(WindowsMenu.WIDTH >= 400.0, "原生高清尺寸应足够宽敞清晰")

func test_multi_enemy_target_selection_and_separate_resolution() -> void:
	var d1 := _def()
	d1.id = "series"
	d1.display_name = "级数"
	var d2 := _def()
	d2.id = "diff"
	d2.display_name = "微分"
	var s := BattleSession.new([d1, d2], [Vector2(50.0, 0.0)])
	s.start()
	assert_eq(s.active_enemy_indices().size(), 2)
	assert_eq(s.status_rows().size(), 3, "状态栏应显示 玩家 + 2 个小怪")

	var m := _menu(s)
	m.cursor = WindowsMenu.IDX_PONDER
	m.confirm_current()
	assert_eq(m.page, WindowsMenu.Page.TARGET, "多敌人时选择寻思应先进入目标选择页")
	assert_eq(m.row_count(), 3, "2 个目标 + 1 行返回")

	# 选中第 2 只小怪（微分）进入寻思选项
	m.cursor = 1
	m.confirm_current()
	assert_eq(m.page, WindowsMenu.Page.PONDER)
	assert_eq(s.selected_target, 1)

	# 仅理解第 2 只小怪：战斗不应结束，第 1 只仍在场
	s.perform(BattleSession.Action.PONDER, {"choice": 1, "target": 1})
	assert_true(s.can_understand_target(1))
	assert_false(s.can_understand_target(0))
	var u1 := s.perform(BattleSession.Action.UNDERSTAND, {"target": 1})
	assert_false(bool(u1["ended"]), "只理解其中一只小怪，战斗应继续")
	assert_eq(s.active_enemy_indices().size(), 1)

	# 只剩 1 只小怪时，选暴算应直接跳过选目标页进入小游戏
	m.open(s)
	m.cursor = WindowsMenu.IDX_ATTACK
	m.confirm_current()
	assert_eq(m.page, WindowsMenu.Page.ATTACK, "只剩 1 个敌人时跳过选目标页")

	# 暴算击败最后 1 只小怪 -> 战斗结束
	var a0 := s.perform(BattleSession.Action.ATTACK, {"accuracy": 1.0, "target": 0})
	assert_true(bool(a0["ended"]))
	assert_eq(int(a0["reason"]), BattleSession.Reason.ENEMY_DEFEATED)

func test_understand_spares_all_ready_targets_at_once() -> void:
	var d1 := _def()
	d1.id = "series"
	d1.display_name = "级数"
	var d2 := _def()
	d2.id = "diff"
	d2.display_name = "微分"
	var s := BattleSession.new([d1, d2], [Vector2(50.0, 0.0)])
	s.start()
	s.perform(BattleSession.Action.PONDER, {"choice": 1, "target": 0})
	s.perform(BattleSession.Action.PONDER, {"choice": 1, "target": 1})
	assert_eq(s.understandable_indices().size(), 2)
	var m := _menu(s)
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append([a, p]))
	m.cursor = WindowsMenu.IDX_UNDERSTAND
	m.confirm_current()
	assert_eq(got.size(), 1, "理解应直接生效，不进选目标子页")
	assert_eq(int(got[0][0]), BattleSession.Action.UNDERSTAND)
	var u := s.perform(BattleSession.Action.UNDERSTAND, {})
	assert_true(bool(u["ended"]), "一次理解应同时理解所有已达标目标并结束战斗")
	assert_eq(int(u["reason"]), BattleSession.Reason.UNDERSTOOD)
