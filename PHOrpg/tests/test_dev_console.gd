@tool
extends McpTestSuite
## 调试控制台：命令注册、参数解析、输出归一化、以及内建命令。
##
## 数据源可注入，所以编辑器里也能测（顺便证明「换个数据源不用改控制台」）。

class FakeState:
	extends RefCounted
	var player_max_hp: float = 5.0
	var player_hp: float = 3.0
	var collected_functions: Array = []
	var understood: Dictionary = {}
	var defeated: Dictionary = {}
	var resolution_log: Array = []
	var current_slot: int = 0

	func restore_hp() -> void:
		player_hp = player_max_hp

	func add_function(n: String) -> bool:
		if collected_functions.has(n):
			return false
		collected_functions.append(n)
		return true

	func mark_understood(id: String) -> void:
		understood[id] = true
		resolution_log.append({"id": id, "kind": 2})

	func mark_defeated(id: String) -> void:
		defeated[id] = true
		resolution_log.append({"id": id, "kind": 1})

	func reset_run() -> void:
		understood.clear()
		defeated.clear()
		resolution_log.clear()
		collected_functions.clear()
		player_hp = player_max_hp

	func save_game(_s: int) -> bool:
		return true

	func load_game(_s: int) -> bool:
		return true

	func slot_summaries() -> Array:
		return []

func suite_name() -> String:
	return "dev_console"

func _console() -> DevConsole:
	var c := track(DevConsole.new()) as DevConsole
	c.state_source = FakeState.new()
	# 模式栈也要注入 —— 编辑器里的 GameState 是占位实例，调用会报错
	c.mode_source = func(): return "OVERWORLD"
	c._ready()
	return c

# ---------------------------------------------------------------- 注册制

func test_builtin_commands_registered() -> void:
	var c := _console()
	var names := c.command_names()
	for n in ["help", "status", "flags", "map", "maps", "goto", "spawn", "hp", "heal",
			"give", "resolve", "unresolve", "fight", "win", "understand", "battle",
			"overlay", "doors", "colliders", "spawns", "agent", "save", "load", "slots",
			"reset", "intro", "death", "menu", "quit", "clear"]:
		assert_true(names.has(n), "缺少命令 " + n)
	assert_true(names.size() >= 30)

func test_names_are_sorted() -> void:
	var c := _console()
	var names := c.command_names()
	var sorted := names.duplicate()
	sorted.sort()
	assert_eq(names, sorted)

func test_register_and_replace() -> void:
	var c := _console()
	c.register_command("dup", "", "", func(_a): return ["first"])
	c.register_command("dup", "", "", func(_a): return ["second"])
	assert_eq(c.submit("dup"), ["second"], "同名人应替换而不是叠加")
	assert_eq(c.command_names().count("dup"), 1)

func test_unregister() -> void:
	var c := _console()
	c.register_command("tmp", "", "", func(_a): return [])
	c.unregister_command("tmp")
	assert_false(c.find_command("tmp").has("name"))
	assert_true(String(c.submit("tmp")[0]).contains("未知命令"))

# ---------------------------------------------------------------- 解析与输出

func test_submit_unknown_and_empty() -> void:
	var c := _console()
	assert_true(String(c.submit("nosuchcmd")[0]).contains("未知命令"))
	assert_eq(c.submit("").size(), 0)
	assert_eq(c.submit("    ").size(), 0)

func test_argv_is_split_and_empty_parts_dropped() -> void:
	var c := _console()
	var got: Array = []
	c.register_command("echoargs", "", "", func(argv): got.append(argv); return ["ok"])
	c.submit("echoargs  a   b  c ")
	assert_eq(got.size(), 1)
	assert_eq(got[0], ["a", "b", "c"])

func test_command_name_is_case_insensitive() -> void:
	var c := _console()
	assert_true(String(c.submit("STATUS")[0]).contains("地图"))

func test_output_normalization() -> void:
	var c := _console()
	c.register_command("s", "", "", func(_a): return "一行")
	c.register_command("arr", "", "", func(_a): return ["a", "b"])
	c.register_command("nul", "", "", func(_a): return null)
	assert_eq(c.submit("s"), ["一行"])
	assert_eq(c.submit("arr"), ["a", "b"])
	assert_eq(c.submit("nul").size(), 0)

func test_scrollback_is_capped() -> void:
	var c := _console()
	for i in range(DevConsole.MAX_LINES + 50):
		c.echo("line %d" % i)
	assert_eq(c.lines.size(), DevConsole.MAX_LINES)

func test_clear_empties_scrollback() -> void:
	var c := _console()
	c.echo("x")
	c.submit("clear")
	assert_eq(c.lines.size(), 0)

func test_gate_covers_the_toggle_key() -> void:
	var c := _console()
	assert_true(c.gate_actions().has("toggle_console"), "否则打开它的那一次按键会立刻关掉它")
	assert_true(c.gate_actions().has("cancel"))

# ---------------------------------------------------------------- 内建命令

func test_help_lists_every_command() -> void:
	var c := _console()
	var out := c.submit("help")
	assert_eq(out.size(), c.command_names().size() + 1)

func test_status_works_without_a_world() -> void:
	var c := _console()
	var out := c.submit("status")
	assert_true(out.size() >= 4, "不在场景树里也要给结果而不是崩")
	assert_true(String(out[1]).contains("OVERWORLD"), "模式读注入的数据源")
	assert_true(String(out[2]).contains("3 / 5"), "血量读注入的数据源")

func test_flags_reads_the_injected_source() -> void:
	var c := _console()
	c.submit("resolve understood lim")
	c.submit("resolve defeated int_face")
	var out := c.submit("flags")
	assert_true(String(out[3]).contains("2"), "流水 2 条")
	assert_eq(out.size(), 4 + 2, "两条流水各一行")

func test_hp_and_heal() -> void:
	var c := _console()
	assert_eq(c.submit("hp 1"), ["血量 = 1"])
	assert_eq(c.submit("heal"), ["血量回满 = 5"])

func test_hp_is_clamped() -> void:
	var c := _console()
	c.submit("hp 99")
	assert_eq(c.submit("hp 0"), ["血量 = 0"])

func test_resolve_command() -> void:
	var c := _console()
	c.submit("resolve understood lim")
	c.submit("resolve defeated int_face")
	var ps := c.state_source
	assert_true((ps.get("understood") as Dictionary).has("lim"))
	assert_true((ps.get("defeated") as Dictionary).has("int_face"))
	assert_eq((ps.get("resolution_log") as Array).size(), 2)

func test_resolve_rejects_bad_kind_and_missing_args() -> void:
	var c := _console()
	assert_true(String(c.submit("resolve whatever lim")[0]).contains("只能是"))
	assert_true(String(c.submit("resolve understood")[0]).contains("用法"))

func test_unresolve_clears_state_but_keeps_the_log() -> void:
	var c := _console()
	c.submit("resolve understood lim")
	c.submit("unresolve lim")
	var ps := c.state_source
	assert_false((ps.get("understood") as Dictionary).has("lim"))
	assert_eq((ps.get("resolution_log") as Array).size(), 1, "流水保留 —— 它记的是「发生过什么」")

func test_give_command() -> void:
	var c := _console()
	assert_true(String(c.submit("give lim")[0]).contains("加入"))
	assert_true(String(c.submit("give lim")[0]).contains("已存在"))

func test_commands_needing_the_world_say_so() -> void:
	var c := _console()
	assert_true(String(c.submit("overlay")[0]).contains("拿不到"))
	assert_true(String(c.submit("fight lim")[0]).contains("没有战斗层"))
	assert_true(String(c.submit("win")[0]).contains("没有战斗"))
	assert_true(String(c.submit("battle")[0]).contains("没有战斗"))
	assert_true(String(c.submit("goto lv0_root")[0]).contains("没有 MapManager"))
	assert_true(String(c.submit("spawn 1 2")[0]).contains("没有玩家"))

func test_usage_messages() -> void:
	var c := _console()
	assert_true(String(c.submit("goto")[0]).contains("用法"))
	assert_true(String(c.submit("hp")[0]).contains("用法"))
	assert_true(String(c.submit("give")[0]).contains("用法"))
	assert_true(String(c.submit("load")[0]).contains("用法"))

func test_save_and_load_use_the_injected_source() -> void:
	var c := _console()
	assert_true(String(c.submit("save 1")[0]).contains("成功"))
	assert_true(String(c.submit("load 1")[0]).contains("成功"))

func test_reset_command() -> void:
	var c := _console()
	c.submit("resolve understood lim")
	c.submit("reset")
	assert_true((c.state_source.get("understood") as Dictionary).is_empty())
