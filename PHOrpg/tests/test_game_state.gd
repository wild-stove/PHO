@tool
extends McpTestSuite
## Core 模块测试：模式栈语义。
## 刻意不依赖 autoload 单例——直接实例化脚本，编辑器内也能跑。

const GameStateScript := preload("res://core/game_state.gd")

var gs
var M: Dictionary = {}

func suite_name() -> String:
	return "core"

func setup() -> void:
	gs = track(GameStateScript.new())
	M = gs.get_script().get_script_constant_map()["Mode"]

func teardown() -> void:
	gs = null
	M = {}

func test_mode_constants_readable() -> void:
	assert_true(M.has("NONE"), "Mode 枚举应可读")
	assert_eq(int(M["NONE"]), 0)
	assert_eq(int(M["OVERWORLD"]), 1)

func test_push_pop_tracks_stack() -> void:
	gs.push_mode(int(M["OVERWORLD"]))
	assert_eq(gs.top(), int(M["OVERWORLD"]))
	assert_eq(gs.stack().size(), 1)
	gs.push_mode(int(M["MENU"]))
	assert_eq(gs.top(), int(M["MENU"]))
	assert_true(gs.has_mode(int(M["OVERWORLD"])))
	gs.pop_mode()
	assert_eq(gs.top(), int(M["OVERWORLD"]))

func test_menu_pauses_what_is_underneath() -> void:
	gs.push_mode(int(M["OVERWORLD"]))
	gs.push_mode(int(M["BATTLE"]))
	assert_false(gs.is_paused(int(M["OVERWORLD"])), "战斗不应定格探索")
	gs.push_mode(int(M["MENU"]))
	assert_true(gs.is_paused(int(M["BATTLE"])), "菜单应定格战斗")
	assert_true(gs.has_mode(int(M["BATTLE"])), "定格 != 卸载")

func test_pause_is_reference_counted() -> void:
	gs.push_mode(int(M["OVERWORLD"]))
	gs.push_mode(int(M["MENU"]))
	gs.push_mode(int(M["MENU"]))
	gs.pop_mode()
	assert_true(gs.is_paused(int(M["OVERWORLD"])), "还有一层菜单压着")
	gs.pop_mode()
	assert_false(gs.is_paused(int(M["OVERWORLD"])))

func test_pop_mode_of_removes_from_the_middle() -> void:
	gs.push_mode(M["OVERWORLD"])
	gs.push_mode(M["MENU"])
	gs.push_mode(M["BATTLE"])
	assert_true(gs.pop_mode_of(M["MENU"]), "能移除夹在中间的模式")
	assert_eq(gs.stack(), [M["OVERWORLD"], M["BATTLE"]], "上面的 BATTLE 不动")
	assert_true(gs.is_active(M["BATTLE"]), "栈顶还是 BATTLE")
	assert_false(gs.pop_mode_of(M["MENU"]), "已经没了就返回 false")

func test_pop_mode_of_gives_back_the_pause() -> void:
	gs.push_mode(M["OVERWORLD"])
	gs.push_mode(M["MENU"])
	assert_true(gs.is_paused(M["OVERWORLD"]), "MENU 入栈会暂停下面那层")
	gs.pop_mode_of(M["MENU"])
	assert_false(gs.is_paused(M["OVERWORLD"]), "移除它要把暂停一并还回去")

func test_superposed_menu_no_longer_strands_the_stack() -> void:
	# 真实事故：控制台(MENU)开着时开战，栈是 [OVERWORLD, MENU, BATTLE]。
	# 关控制台若弹栈顶，弹掉的是 BATTLE，MENU 就永远卡住（面板再也打不开）。
	gs.push_mode(M["OVERWORLD"])
	gs.push_mode(M["MENU"])
	gs.push_mode(M["BATTLE"])
	gs.pop_mode_of(M["MENU"])
	gs.pop_mode_of(M["BATTLE"])
	assert_eq(gs.stack(), [M["OVERWORLD"]], "两层都清掉之后回到干净的探索态")

func test_replace_top_and_clear() -> void:
	gs.push_mode(int(M["OVERWORLD"]))
	gs.replace_top(int(M["BATTLE"]))
	assert_eq(gs.stack().size(), 1)
	assert_eq(gs.top(), int(M["BATTLE"]))
	gs.push_mode(int(M["MENU"]))
	gs.clear()
	assert_true(gs.is_empty())
	assert_eq(gs.top(), int(M["NONE"]))
	assert_false(gs.is_paused(int(M["BATTLE"])), "clear 后不应残留暂停计数")

func test_signals_fire_on_change() -> void:
	var log: Array = []
	gs.top_changed.connect(func(f, t): log.append([f, t]))
	gs.push_mode(int(M["OVERWORLD"]))
	gs.push_mode(int(M["BATTLE"]))
	assert_eq(log.size(), 2)
	assert_eq(log[1][0], int(M["OVERWORLD"]))
	assert_eq(log[1][1], int(M["BATTLE"]))