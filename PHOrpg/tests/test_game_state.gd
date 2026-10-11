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