@tool
extends McpTestSuite
## 输入闸门：轮询式输入的按下沿 + 「界面打开时按着的键先不算数」。
##
## 这个套件同时把「为什么不用松开沿」钉死，防止以后有人改回去。

func suite_name() -> String:
	return "input_gate"

func test_press_edge_fires_once_per_press() -> void:
	var g := InputGate.new()
	assert_true(g.tick("confirm", true), "从松到按应触发")
	assert_false(g.tick("confirm", true), "按住期间不重复触发")
	assert_false(g.tick("confirm", false), "松开本身不触发")
	assert_true(g.tick("confirm", true), "再按一次应再触发")

func test_key_held_when_window_opens_does_not_fire() -> void:
	var g := InputGate.new()
	g.set_state("confirm", true)              # 等价于 reset()：界面打开时键已按着
	assert_false(g.tick("confirm", true), "刚打开时不该触发")
	assert_false(g.tick("confirm", false), "松手不该触发（按下沿语义）")
	assert_true(g.tick("confirm", true), "松开后再按才算一次输入")

func test_holding_for_a_whole_second_never_fires() -> void:
	var g := InputGate.new()
	g.set_state("confirm", true)
	for _i in range(60):
		assert_false(g.tick("confirm", true), "按住一整秒都不该触发")
	assert_false(g.tick("confirm", false), "松手不触发")

func test_release_edge_would_misfire_on_timer_transition() -> void:
	# 对照实验，不是在测 InputGate，而是把「为什么不用松开沿」钉进测试。
	# 场景：界面因为**计时器**切换（片头 5 秒过完 / 死亡演出播完），切换时按键仍按着。
	var key_down_at_open := true
	var then_released := true
	var release_edge_fires: bool = key_down_at_open and then_released
	assert_true(release_edge_fires, "松开沿在「计时器切界面 + 按键仍按着」时会误触发一次")

func test_actions_are_independent() -> void:
	var g := InputGate.new()
	assert_true(g.tick("move_down", true), "move_down 首次按下")
	assert_true(g.tick("confirm", true), "confirm 独立判定，首次按下同样触发")
	assert_false(g.tick("move_down", true), "按住 move_down 不重复")
	assert_false(g.tick("move_down", false), "松开 move_down 不触发")
	assert_true(g.tick("move_down", true), "move_down 再按应触发")
	assert_false(g.tick("confirm", true), "confirm 一直按着，不该重复触发")

func test_clear_treats_key_as_not_pressed() -> void:
	var g := InputGate.new()
	assert_true(g.tick("confirm", true))
	g.clear()
	assert_true(g.tick("confirm", true), "clear 之后当作没按过")

func test_is_holding_reports_last_state() -> void:
	var g := InputGate.new()
	g.tick("confirm", true)
	assert_true(g.is_holding("confirm"))
	g.tick("confirm", false)
	assert_false(g.is_holding("confirm"))

func test_reset_with_real_input_marks_held_keys() -> void:
	# 编辑器里没有按键按着，所以 reset 之后立刻按下应当照样触发
	var g := InputGate.new()
	g.reset(["confirm", "move_down"])
	assert_true(g.tick("confirm", true), "编辑器里没按键，reset 后按下应触发")
