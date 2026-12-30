@tool
extends McpTestSuite
## 玩家面板：状态 / 背包 / 进度，以及「节」这个扩展点。
##
## 面板的数据来源可注入（state_source），所以编辑器里也能测 —— 顺便证明
## 「换一个数据源不用改面板」。

class FakeState:
	extends RefCounted
	var player_max_hp: float = 5.0
	var player_hp: float = 3.0
	var inventory: Inventory = Inventory.new()
	var effects: PlayerEffects = PlayerEffects.new()
	var understood: Dictionary = {"lim": true}
	var defeated: Dictionary = {"int_face": true}

	func heal(amount: float) -> float:
		player_hp = minf(player_hp + amount, player_max_hp)
		return player_hp

func suite_name() -> String:
	return "player_panel"

func _panel(hp: float = 3.0, bag: Array = ["lim", "i"]) -> PlayerStatusPanel:
	var p := track(PlayerStatusPanel.new()) as PlayerStatusPanel
	var fake := FakeState.new()
	fake.player_hp = hp
	for id in bag:
		fake.inventory.add(String(id))
	p.state_source = fake
	p._ready()
	return p

func _rows_of(p: PlayerStatusPanel, id: String) -> Array:
	for s in p.sections:
		if String(s["id"]) == id:
			return p.rows_of(s)
	return []

# ---------------------------------------------------------------- 默认三节

func test_default_sections() -> void:
	var p := _panel()
	assert_eq(p.section_ids(), ["status", "bag", "progress", "controls"])
	assert_true(p.has_section("bag"))

func test_status_shows_hp_and_ratio() -> void:
	var p := _panel(3.0)
	var rows := _rows_of(p, "status")
	assert_true(rows.size() >= 2)
	assert_eq(String(rows[0]["value"]), "3 / 5")
	assert_true(absf(float(rows[0]["ratio"]) - 0.6) < 0.001)

func test_status_shows_down_when_zero() -> void:
	var p := _panel(0.0)
	assert_eq(String(_rows_of(p, "status")[1]["value"]), "倒下")

func test_bag_lists_items() -> void:
	var p := _panel(3.0, ["lim", "i"])
	var rows := _rows_of(p, "bag")
	assert_eq(rows.size(), 2, "函数和碎片在背包里是同一张清单")
	assert_eq(String(rows[0]["label"]), "i", "按物品 id 排序：i 在 lim 前")
	assert_eq(String(rows[1]["label"]), "lim")

func test_empty_bag_yields_no_rows() -> void:
	var p := _panel(3.0, [])
	assert_eq(_rows_of(p, "bag").size(), 0, "空背包由面板统一画「（空）」")

func test_progress_counts_and_lists() -> void:
	var p := _panel()
	var rows := _rows_of(p, "progress")
	assert_eq(String(rows[0]["value"]), "1", "已理解 1 个")
	assert_eq(String(rows[1]["value"]), "1", "暴算击败 1 个")
	# 名单显示的是**显示名**（lim 的显示名就是 lim；int_face 的显示名是 ∫），所以不能按 id 断言
	assert_eq(String(rows[2]["value"]), "lim")
	assert_false(String(rows[3]["value"]) == "（无）", "击败过应当有人")
	assert_false(String(rows[3]["value"]).contains("lim"), "理解过的不列进击败过")

func test_understood_wins_in_the_lists() -> void:
	var p := track(PlayerStatusPanel.new()) as PlayerStatusPanel
	var fake := FakeState.new()
	fake.understood = {"lim": true}
	fake.defeated = {"lim": true, "int_face": true}
	p.state_source = fake
	p._ready()
	var rows := _rows_of(p, "progress")
	assert_eq(String(rows[1]["value"]), "1", "两种都发生过的只算在击败里一次")
	assert_false(String(rows[3]["value"]) == "（无）", "int_face 应出现在「击败过」里")
	assert_false(String(rows[3]["value"]).contains("lim"), "理解过的不再列进「击败过」")

# ---------------------------------------------------------------- 扩展点

func test_register_section_grows_the_window() -> void:
	var p := _panel()
	var before := p.size.y
	p.register_section("equip", "装备", func(): return [{"label": "空", "value": "", "ratio": -1.0}])
	assert_eq(p.section_ids().size(), 5)
	assert_true(p.size.y > before, "加一节应把窗口撑高")
	p.unregister_section("equip")
	assert_eq(p.section_ids().size(), 4)
	assert_true(absf(p.size.y - before) < 0.001, "移除后高度应还原")

func test_register_at_position() -> void:
	var p := _panel()
	p.register_section("first", "第一节", func(): return [], 0)
	assert_eq(String(p.section_ids()[0]), "first")
	p.unregister_section("first")
	assert_eq(String(p.section_ids()[0]), "status")

func test_same_id_replaces_instead_of_stacking() -> void:
	var p := _panel()
	p.register_section("status", "状态改", func(): return [{"label": "X", "value": "1", "ratio": -1.0}])
	assert_eq(p.section_ids().size(), 4, "同 id 应替换")
	assert_eq(String(_rows_of(p, "status")[0]["label"]), "X")

func test_provider_returning_non_array_is_empty() -> void:
	var p := _panel()
	p.register_section("bad", "坏节", func(): return 42)
	assert_eq(p.rows_of(p.sections[p.sections.size() - 1]).size(), 0)

func test_invalid_callable_is_empty() -> void:
	var p := _panel()
	p.register_section("dead", "无效", Callable())
	assert_eq(p.rows_of(p.sections[p.sections.size() - 1]).size(), 0)
	assert_true(p.total_row_count() >= 3)

func test_provider_is_live_not_cached() -> void:
	var p := track(PlayerStatusPanel.new()) as PlayerStatusPanel
	var fake := FakeState.new()
	fake.player_hp = 5.0
	p.state_source = fake
	p._ready()
	assert_eq(String(_rows_of(p, "status")[0]["value"]), "5 / 5")
	fake.player_hp = 1.0
	assert_eq(String(_rows_of(p, "status")[0]["value"]), "1 / 5", "provider 每次调用都重新取，不缓存")

# ---------------------------------------------------------------- 回忆面板（可操作）

func test_only_rows_with_actions_are_selectable() -> void:
	var p := _panel(3.0, ["lim", "i"])
	assert_eq(p.action_rows().size(), 2, "状态行 / 进度行不可选，只有背包行可选")
	assert_eq(p.focus_idx, 0)

func test_empty_bag_has_nothing_to_select() -> void:
	var p := _panel(3.0, [])
	assert_eq(p.action_rows().size(), 0)
	p.move_focus(1)
	assert_eq(p.focus_idx, 0, "没得选时光标不动")
	assert_eq(p.activate_current(), "", "确认也不该崩")

func test_cursor_wraps_around() -> void:
	var p := _panel(3.0, ["lim", "i"])
	p.move_focus(-1)
	assert_eq(p.focus_idx, 1, "到头绕回最后一行")
	p.move_focus(1)
	assert_eq(p.focus_idx, 0)

func test_confirm_equips_then_unequips() -> void:
	var p := _panel(3.0, ["lim"])
	p.focus_idx = 0
	var msg := p.activate_current()
	assert_true(msg.contains("穿上"), msg)
	assert_true((p.state_source.get("inventory") as Inventory).is_equipped("lim"))
	assert_eq(p.message, msg, "结果要留在面板底部")
	msg = p.activate_current()
	assert_true(msg.contains("脱下"), msg)
	assert_false((p.state_source.get("inventory") as Inventory).is_equipped("lim"))

func test_equip_reports_when_capacity_is_full() -> void:
	var p := _panel(3.0, ["lim", "i"])
	var inv := p.state_source.get("inventory") as Inventory
	inv.set_capacity(1)
	p.focus_idx = 0
	p.activate_current()
	p.move_focus(1)
	var msg := p.activate_current()
	assert_true(msg.contains("容量不够"), msg)
	assert_eq(inv.equipped_count(), 1, "失败不能改变状态")

func test_using_a_fragment_consumes_and_starts_the_effect() -> void:
	var p := _panel(1.0, ["frag_series"])
	p.focus_idx = 0
	var msg := p.activate_current()
	assert_true(msg.contains("回复"), msg)
	var inv := p.state_source.get("inventory") as Inventory
	assert_false(inv.has("frag_series"), "用完就消耗掉")
	var fx = p.state_source.get("effects")
	assert_true(int(fx.heal_ticks_left) > 0, "回血应该已经排上队")

func test_using_an_equipment_directly_is_rejected() -> void:
	var p := _panel(3.0, ["lim"])
	var msg := p.perform({"kind": "use", "id": "lim"})
	assert_true(msg.contains("穿上才生效"), msg)

func test_using_something_not_in_the_bag() -> void:
	var p := _panel(3.0, [])
	var msg := p.perform({"kind": "use", "id": "frag_series"})
	assert_true(msg.contains("没有"), msg)

func test_unknown_item_degrades_politely() -> void:
	var p := _panel(3.0, [])
	assert_true(p.perform({"kind": "equip", "id": "nonexistent"}).contains("容量不够"))

func test_bag_pages_at_four_rows() -> void:
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta"])
	assert_eq(_rows_of(p, "bag").size(), BagView.PAGE_ROWS, "一页最多四行")
	assert_eq(p.action_rows().size(), BagView.PAGE_ROWS)

func test_page_number_lives_in_the_title_not_a_row() -> void:
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta"])
	var bag: Dictionary = p.sections[1]
	assert_true(p.section_title(bag).contains("第 1 / 2 页"), p.section_title(bag))
	assert_eq(_rows_of(p, "bag").size(), 4, "页码不占行，否则一页就不止四行")

func test_single_page_hides_the_number() -> void:
	var p := _panel(3.0, ["lim"])
	assert_false(p.section_title(p.sections[1]).contains("页"))

func test_up_down_stay_inside_the_page() -> void:
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta"])
	assert_eq(BagView.page_of(p.focus_idx), 0)
	for _i in range(3):
		p.move_focus(1)
	assert_eq(p.focus_idx, 3, "走到本页最后一行")
	p.move_focus(1)
	assert_eq(p.focus_idx, 0, "上下键在本页里绕回，**不翻页**")
	assert_eq(BagView.page_of(p.focus_idx), 0)

func test_left_right_turn_the_page() -> void:
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta"])
	p.turn_page(1)
	assert_eq(BagView.page_of(p.focus_idx), 1, "右翻页")
	assert_eq(_rows_of(p, "bag").size(), 1, "第二页只剩一件")
	assert_true(p.section_title(p.sections[1]).contains("第 2 / 2 页"))
	p.turn_page(-1)
	assert_eq(BagView.page_of(p.focus_idx), 0, "左翻页")

func test_turn_page_stops_at_the_edges() -> void:
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta"])
	p.turn_page(-1)
	assert_eq(BagView.page_of(p.focus_idx), 0, "已经在首页就不动")
	p.turn_page(1)
	p.turn_page(1)
	assert_eq(BagView.page_of(p.focus_idx), 1, "已经在末页也不动")

func test_turn_page_keeps_the_column() -> void:
	# 8 件 -> 两页都满 4 行，第 3 列在两边都存在（6 件的话第 2 页只有 2 行，列会被夹掉）
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta", "contour", "frag_series", "frag_diff"])
	p.move_focus(1)
	p.move_focus(1)          # 本页第 3 行
	assert_eq(BagView.slot_of(p.focus_idx), 2)
	p.turn_page(1)
	assert_eq(BagView.slot_of(p.focus_idx), 2, "翻页后留在同一位置")
	assert_eq(p.focus_idx, 6, "第 2 页的第 3 个")

func test_turn_page_clamps_on_a_shorter_page() -> void:
	# 5 件 -> 第 2 页只剩 1 行，列位置只能夹到 0
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta"])
	p.move_focus(1)
	p.move_focus(1)
	p.turn_page(1)
	assert_eq(p.focus_idx, 4, "第 2 页只有一行，光标落到它上面")
	assert_eq(BagView.slot_of(p.focus_idx), 0)

func test_activating_on_the_second_page_hits_the_right_item() -> void:
	# 背包按 id 排序：epsdelta / grad / i / lim / matrix
	var p := _panel(3.0, ["lim", "i", "matrix", "grad", "epsdelta"])
	p.turn_page(1)
	assert_eq(p.focus_idx, 4)
	var msg := p.activate_current()
	assert_true(msg.contains("矩阵方块"), "第二页那一行才对，实得 " + msg)

# ---------------------------------------------------------------- 开关

func test_gate_covers_every_key_the_panel_polls() -> void:
	var p := _panel()
	var acts: Array = p.gate_actions()
	assert_true(acts.has("open_panel"), "面板认得的键都要进闸门，否则打开它的那一次按键会立刻关掉它")
	assert_true(acts.has("cancel"), "Esc 也要认")
	assert_true(acts.has("move_up"))

func test_close_emits_closed_and_hides() -> void:
	var p := _panel()
	var got := [false]
	p.closed.connect(func(): got[0] = true)
	p.close()
	assert_true(got[0])
	assert_false(p.visible)
