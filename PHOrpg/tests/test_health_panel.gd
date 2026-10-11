@tool
extends McpTestSuite
## M3 修正批：血量独立窗口（从行动菜单里拆出来）。

func suite_name() -> String:
	return "health"

func _session(hp: float = 3.0) -> BattleSession:
	var d := NPCDefinition.new()
	d.display_name = "∫"
	d.max_hp = 1.0
	var s := BattleSession.new(d, [])
	s.start()
	s.player_hp = hp
	return s

func test_shows_player_and_enemy() -> void:
	var p := track(HealthPanel.new()) as HealthPanel
	p.set_session(_session())
	p._process(0.016)
	assert_eq(p.row_count(), 2, "玩家 + 主目标")
	assert_true(p.size.y > HealthPanel.TITLE_H)

func test_still_present_without_a_battle() -> void:
	var p := track(HealthPanel.new()) as HealthPanel
	p.set_session(null)
	p._process(0.016)
	assert_eq(p.row_count(), 0)
	assert_true(p.size.y > 0.0, "没战斗时也要是一个框，而不是缩成 0")

func test_rows_track_damage() -> void:
	var s := _session(5.0)
	var p := track(HealthPanel.new()) as HealthPanel
	p.set_session(s)
	p._process(0.016)
	var before: Array = p._rows.duplicate(true)
	s.apply_damage(2.0)
	p._process(0.016)
	assert_true(absf(float(p._rows[0]["ratio"]) - 0.6) < 0.001, "血条比例应跟着掉血")
	assert_true(p._rows != before, "数据变了应触发重排")
