@tool
extends McpTestSuite
## M3c 测试：Win95 菜单的布局、命中、可用性与光标导航。
## 菜单是 Control，但逻辑不依赖场景树，所以可以直接 new 出来测。

func suite_name() -> String:
	return "menu"

func _session(understandable: bool = false) -> BattleSession:
	var d := NPCDefinition.new()
	d.display_name = "∫面"
	d.max_hp = 1.0
	d.ponder_step = 0.2
	d.ponder_lines = ["你懂了。"]
	d.ponder_options = ["错", "对"]
	d.ponder_correct = 1
	var r := UnderstandingRule.new()
	r.min_understanding = 0.2
	d.understand_rule = r
	var s := BattleSession.new(d, [Vector2(50.0, 0.0), Vector2(120.0, 0.0)])
	s.start()
	if understandable:
		s.perform(BattleSession.Action.PONDER, {"choice": 1})
	return s

func _menu(s: BattleSession) -> WindowsMenu:
	var m := track(WindowsMenu.new()) as WindowsMenu
	m.open(s)
	return m

func test_layout_hit_test_matches_rects() -> void:
	var m := _menu(_session())
	for i in range(WindowsMenu.ROOT_COUNT):
		var r := m.item_rect(i)
		assert_true(r.size.x > 0.0 and r.size.y > 0.0)
		assert_eq(m.item_at(r.get_center()), i, "按钮中点应命中第 %d 项" % i)
	assert_true(m.item_rect(0).end.y <= m.item_rect(1).position.y + 0.001, "相邻按钮不该重叠")
	assert_eq(m.item_at(Vector2(m.size.x * 0.5, 2.0)), -1, "标题栏不是按钮")

func test_title_bar_is_the_drag_area() -> void:
	var m := _menu(_session())
	assert_true(m.title_rect().has_point(Vector2(m.size.x * 0.5, 8.0)), "标题栏应可作为拖拽抓取区")
	assert_false(m.title_rect().has_point(Vector2(m.size.x * 0.5, m.size.y - 4.0)), "底部不是标题栏")

func test_understand_greyed_until_condition_met() -> void:
	var m := _menu(_session(false))
	assert_false(m.is_enabled(WindowsMenu.IDX_UNDERSTAND), "条件不满足时「理解」应置灰")
	assert_true(m.is_enabled(WindowsMenu.IDX_ATTACK))
	assert_true(m.is_enabled(WindowsMenu.IDX_PONDER))
	assert_true(m.is_enabled(WindowsMenu.IDX_RECALL))

	var m2 := _menu(_session(true))
	assert_true(m2.is_enabled(WindowsMenu.IDX_UNDERSTAND), "寻思到位后「理解」应解锁")

func test_cursor_skips_disabled_item() -> void:
	var m := _menu(_session(false))
	m.cursor = WindowsMenu.IDX_RECALL
	m.move_cursor(1)
	assert_eq(m.cursor, WindowsMenu.IDX_ATTACK, "理解不可用时往下应回绕到暴算")
	m.move_cursor(-1)
	assert_eq(m.cursor, WindowsMenu.IDX_RECALL, "往上应回到回忆")

func test_open_starts_on_first_enabled() -> void:
	var m := _menu(_session(true))
	assert_eq(m.cursor, WindowsMenu.IDX_ATTACK)

func test_confirm_rejects_disabled_and_enters_subpage() -> void:
	var m := _menu(_session(false))
	var got: Array = []
	m.action_resolved.connect(func(a, p): got.append(a))
	m.cursor = WindowsMenu.IDX_UNDERSTAND
	m.confirm_current()
	assert_eq(got.size(), 0, "置灰项不能被选中")
	m.cursor = WindowsMenu.IDX_PONDER
	m.confirm_current()
	assert_eq(got.size(), 0, "有对话选项时应先进入子页，而不是直接出结果")
	assert_eq(m.page, WindowsMenu.Page.PONDER)
	m.confirm_current()
	assert_eq(got.size(), 1)
	assert_eq(int(got[0]), BattleSession.Action.PONDER)

func test_menu_no_longer_holds_hp_panel() -> void:
	var m := _menu(_session())
	var expected: float = WindowsMenu.TITLE_H + WindowsMenu.PAD * 2.0 + float(WindowsMenu.ROOT_COUNT) * WindowsMenu.ITEM_H + float(WindowsMenu.ROOT_COUNT - 1) * WindowsMenu.ITEM_GAP
	assert_true(absf(m.size.y - expected) < 0.001, "血量拆出去之后，菜单高度只由标题 + 行决定")

func test_close_clears_session() -> void:
	var m := _menu(_session())
	m.close()
	assert_false(m.visible)
	assert_true(m.session == null)
	assert_false(m.is_enabled(WindowsMenu.IDX_ATTACK), "关掉后没有任何可选项")
