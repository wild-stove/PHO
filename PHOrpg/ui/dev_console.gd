class_name DevConsole
extends Win95ListWindow
## 工程调试控制台：~ 打开。**所有调试入口都收在这里**。
##
## 命令是注册制的 —— ⟨register_command(name, args, help, handler)⟩，
## handler 收 argv 返回若干输出行。加命令不用动界面。
##
## 为什么要它：以前调试全靠 MCP 的 game_eval 打字，只有我能用；收进控制台之后
## 你在游戏里就能自己看状态、开关判定框、跳图、开战、改进度。

signal closed()

const LINE_H := 15.0
const CPAD := 8.0
const MAX_LINES := 500
const PROMPT := "> "

## 进度数据来源。默认 Progress 全局；测试可以注入。
var state_source: Object = null

## 模式栈的文字。默认走 GameState；测试可以注入。
## 为什么要单独一个注入口：编辑器里的 GameState 是**占位实例**，
## 而占位实例的 ⟨has_method()⟩ 会返回 true、调用却报错（坑 45），所以不能靠它兜底。
var mode_source: Callable = Callable()

var commands: Array = []          # [{name, args, help, handler}]
var lines: Array = []
var input_text: String = ""

var _font: Font = null

func _ps() -> Object:
	return state_source if state_source != null else Progress

func _ready() -> void:
	super()
	title = "控制台"
	_font = _make_font()
	_register_default_commands()

func _make_font() -> Font:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	return f

# ---------------------------------------------------------------- 命令注册（扩展点）

func register_command(name: String, args: String, help: String, handler: Callable) -> void:
	unregister_command(name)
	commands.append({"name": name, "args": args, "help": help, "handler": handler})
	commands.sort_custom(func(a, b): return String(a["name"]) < String(b["name"]))

func unregister_command(name: String) -> void:
	for i in range(commands.size() - 1, -1, -1):
		if String(commands[i]["name"]) == name:
			commands.remove_at(i)

func command_names() -> Array:
	var out: Array = []
	for c in commands:
		out.append(String(c["name"]))
	return out

func find_command(name: String) -> Dictionary:
	for c in commands:
		if String(c["name"]) == name:
			return c
	return {}

# ---------------------------------------------------------------- 回显

func echo(text: String) -> void:
	for part in text.split("\n"):
		lines.append(part)
	while lines.size() > MAX_LINES:
		lines.pop_front()
	queue_redraw()

func echo_all(arr: Array) -> void:
	for l in arr:
		echo(String(l))

func clear_lines() -> void:
	lines.clear()
	queue_redraw()

## 执行一行命令，返回它产生的输出（测试直接调这个）。
func submit(text: String) -> Array:
	input_text = ""
	var line := text.strip_edges()
	if line == "":
		return []
	echo(PROMPT + line)
	var parts := line.split(" ", false)
	var name := String(parts[0]).to_lower()
	var argv: Array = []
	for i in range(1, parts.size()):
		argv.append(String(parts[i]))
	var cmd := find_command(name)
	if cmd.is_empty():
		var miss := ["未知命令：%s（输入 help 看列表）" % name]
		echo_all(miss)
		return miss
	var handler: Callable = cmd["handler"]
	if not handler.is_valid():
		return []
	var res = handler.call(argv)
	var out: Array = []
	if res is Array:
		for r in res:
			out.append(String(r))
	elif res is String:
		out.append(res)
	elif res != null:
		out.append(str(res))
	echo_all(out)
	return out

# ---------------------------------------------------------------- 开关

func gate_actions() -> Array:
	var a: Array = NAV_ACTIONS.duplicate()
	a.append("toggle_console")
	return a

func relayout() -> void:
	if not is_inside_tree():
		size = Vector2(width, 220.0)
		return
	var vp := get_viewport_rect().size
	size = Vector2(vp.x, maxf(vp.y * 0.45, 200.0))
	queue_redraw()

func place() -> void:
	if not is_inside_tree():
		return
	position = Vector2(0.0, get_viewport_rect().size.y - size.y)
	_clamp()

func open() -> void:
	relayout()
	super()
	if lines.is_empty():
		echo("PHOrpg 调试控制台 —— 输入 help 看命令；~ 或 Esc 关闭")

func close() -> void:
	super()
	closed.emit()

func _process(_delta: float) -> void:
	if not visible:
		return
	if _pressed_edge("toggle_console") or _pressed_edge("cancel"):
		close()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			submit(input_text)
		KEY_BACKSPACE:
			input_text = input_text.substr(0, maxi(input_text.length() - 1, 0))
			queue_redraw()
		KEY_ESCAPE:
			close()
		KEY_QUOTELEFT:
			pass                      # ~ 由闸门负责关闭，不写进输入框
		KEY_SPACE:
			input_text += " "
			queue_redraw()
		_:
			var ch := ""
			if k.unicode >= 32 and k.unicode < 127:
				ch = String.chr(k.unicode)
			elif k.keycode >= 32 and k.keycode < 127:
				# 程序化注入的按键不带 unicode，退回 keycode
				# （ASCII 范围内 keycode 就等于字符码），这样自动化也能打字
				ch = String.chr(k.keycode)
				if not k.shift_pressed:
					ch = ch.to_lower()
			if ch != "":
				input_text += ch
				queue_redraw()
	get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- 绘制

func visible_line_count() -> int:
	return maxi(int((size.y - TITLE_H - CPAD * 2.0 - LINE_H) / LINE_H), 1)

func _draw() -> void:
	Win95.raised(self, Rect2(Vector2.ZERO, size))
	Win95.title_bar(self, title_rect(), title)
	var font := _font if _font != null else ThemeDB.fallback_font

	var area := visible_line_count()
	var first := maxi(lines.size() - area, 0)
	var y := TITLE_H + CPAD
	for i in range(first, lines.size()):
		draw_string(font, Vector2(CPAD, y + 11.0), String(lines[i]),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - CPAD * 2.0, 11, Win95.TEXT)
		y += LINE_H

	# 输入行
	var iy := size.y - CPAD - LINE_H
	draw_line(Vector2(CPAD, iy), Vector2(size.x - CPAD, iy), Win95.SHADOW, 1.0)
	draw_string(font, Vector2(CPAD, iy + 12.0), PROMPT + input_text,
		HORIZONTAL_ALIGNMENT_LEFT, size.x - CPAD * 2.0, 11, Win95.TEXT)
	var caret_x := CPAD + font.get_string_size(PROMPT + input_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_line(Vector2(caret_x + 1.0, iy + 3.0), Vector2(caret_x + 1.0, iy + 13.0), Win95.TEXT, 1.0)

# ---------------------------------------------------------------- 取场景里的东西

func _mm() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("map_manager")

func _bl() -> BattleLayer:
	if not is_inside_tree():
		return null
	return get_tree().root.find_child("BattleLayer", true, false) as BattleLayer

func _fd() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.find_child("FlowDirector", true, false)

func _ov() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.find_child("DebugOverlay", true, false)

func _player() -> Node2D:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("player") as Node2D

func _toggle_prop(node: Node, prop: String, argv: Array, label: String) -> Array:
	if node == null:
		return ["（拿不到 " + label + "）"]
	var want := bool(node.get(prop))
	if argv.size() >= 1:
		want = ["on", "1", "true"].has(String(argv[0]).to_lower())
	else:
		want = not want
	node.set(prop, want)
	return ["%s = %s" % [label, "开" if want else "关"]]

# ---------------------------------------------------------------- 默认命令

func _register_default_commands() -> void:
	register_command("help", "", "列出所有命令", _cmd_help)
	register_command("clear", "", "清屏", _cmd_clear)
	register_command("status", "", "一行摘要：地图 / 模式 / 血量 / 位置", _cmd_status)
	register_command("flags", "", "进度：理解 / 击败 / 流水 / 函数库", _cmd_flags)
	register_command("perf", "", "帧率与粒子数", _cmd_perf)
	register_command("map", "", "当前地图与落点", _cmd_map)
	register_command("maps", "", "所有已注册地图", _cmd_maps)
	register_command("goto", "<map_id> [spawn]", "切到某张地图", _cmd_goto)
	register_command("spawn", "<x> <y>", "把玩家挪到坐标", _cmd_spawn)
	register_command("hp", "<n>", "设置玩家血量", _cmd_hp)
	register_command("heal", "", "回满血", _cmd_heal)
	register_command("give", "<函数名>", "把函数加入函数库", _cmd_give)
	register_command("capacity", "[n]", "查看 / 设定装备容量（全局，进存档）", _cmd_capacity)
	register_command("equip", "<物品 id>", "穿上装备（受容量限制，没有替换）", _cmd_equip)
	register_command("unequip", "<物品 id>", "脱下装备", _cmd_unequip)
	register_command("resolve", "<understood|defeated> <npc_id>", "标记某个单位的结局", _cmd_resolve)
	register_command("unresolve", "<npc_id>", "清掉某个单位的结局", _cmd_unresolve)
	register_command("fight", "<npc_id>", "直接开一场战斗", _cmd_fight)
	register_command("win", "", "立刻以暴算击败结束当前战斗", _cmd_win)
	register_command("understand", "", "立刻以理解结束当前战斗", _cmd_understand)
	register_command("battle", "", "当前战斗状态", _cmd_battle)
	register_command("overlay", "[on|off]", "判定框总开关", _cmd_overlay)
	register_command("doors", "[on|off]", "门与触发区", _cmd_doors)
	register_command("colliders", "[on|off]", "碰撞体", _cmd_colliders)
	register_command("spawns", "[on|off]", "落点标记", _cmd_spawns)
	register_command("agent", "[on|off]", "玩家判定框", _cmd_agent)
	register_command("tint", "[on|off]", "近景新增内容分色（调试核对，默认 on）", _cmd_tint)
	register_command("colors", "", "重读近景分色表（res://data/near/colors.json）", _cmd_colors)
	register_command("where", "", "当前地图 / 玩家所在的近景窗口格坐标（与近景编辑器同一套）", _cmd_where)
	register_command("ruler", "[on|off]", "画面上画坐标尺（每 5 格一个数字，截图带坐标）", _cmd_ruler)
	register_command("save", "[槽位]", "存档", _cmd_save)
	register_command("load", "<槽位>", "读档", _cmd_load)
	register_command("slots", "", "存档槽位概览", _cmd_slots)
	register_command("reset", "", "清空进度（等于新游戏）", _cmd_reset)
	register_command("intro", "", "播放片头", _cmd_intro)
	register_command("death", "", "播放死亡演出", _cmd_death)
	register_command("menu", "", "回主界面", _cmd_menu)
	register_command("quit", "", "退出游戏", _cmd_quit)

# ---------------------------------------------------------------- 观察

## 近景窗口格坐标：和 ⟨近景编辑器⟩ 里 op 的 x/y、以及你框选时的格号完全一致
func _cmd_where(_argv: Array) -> Array:
	var mm := get_tree().get_first_node_in_group("map_manager")
	if mm == null or mm.get("current_map") == null:
		return ["没有当前地图"]
	var map = mm.get("current_map")
	var sc: Node2D = null
	for n in map.get_children():
		if n is Scenery:
			sc = n as Node2D
	var out: Array = ["地图 %s（%s）" % [mm.get("current_map_id"), map.name]]
	var eng: Vector2i = TreeSource.MAP_ENG.get(String(mm.get("current_map_id")), Vector2i.ZERO)
	out.append("  工程区 %dx%d 格；近景窗口 %s 格" % [eng.x, eng.y, (str(sc.grid_cols) + "x" + str(sc.grid_rows)) if sc != null else "-"])
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p != null:
		out.append("  玩家世界坐标 (%.1f, %.1f)" % [p.global_position.x, p.global_position.y])
		if sc != null:
			var q: Vector2 = sc.global_position + sc.origin
			var cs: Vector2 = sc.cell_size
			var cx := int(floor((p.global_position.x - q.x) / cs.x))
			var cy := int(floor((p.global_position.y - q.y) / cs.y))
			out.append("  ★ 近景窗口格 (x=%d, y=%d)  ← 编辑器里就是这一格" % [cx, cy])
	var ov := get_tree().root.find_child("DebugOverlay", true, false)
	if ov != null:
		out.append("  坐标尺 ruler = %s（ruler on 打开）" % ("on" if bool(ov.get("show_ruler")) else "off"))
	return out

func _cmd_ruler(argv: Array) -> Array:
	var ov := get_tree().root.find_child("DebugOverlay", true, false)
	if ov == null:
		return ["找不到 DebugOverlay"]
	var on := true if argv.is_empty() else String(argv[0]).to_lower() != "off"
	ov.set("show_ruler", on)
	(ov as CanvasItem).queue_redraw()
	return ["坐标尺 = %s（每 5 格一个数字，坐标是近景窗口格）" % ("on" if on else "off")]

## 重读颜色表并让已加载的近景重新上色 —— 改 colors.json 后敲一次即可生效
func _cmd_colors(_argv: Array) -> Array:
	var m := NearOverlay.reload_colors()
	var out: Array = ["近景分色表（改 data/near/colors.json 后敲本命令即生效）："]
	for k in m.keys():
		out.append("  %s = %s" % [k, m[k]])
	out.append("  tint = %s" % ("on" if NearOverlay.tint_enabled else "off"))
	for nd in get_tree().get_nodes_in_group("scenery"):
		if nd is CanvasItem:
			(nd as CanvasItem).queue_redraw()
		if nd.has_method("rebuild"):
			nd.call("rebuild")
	return out

## 分色开关：关掉就是「新增内容和树一个色」的最终观感
func _cmd_tint(argv: Array) -> Array:
	NearOverlay.tint_enabled = true if argv.is_empty() else String(argv[0]).to_lower() != "off"
	for nd in get_tree().get_nodes_in_group("scenery"):
		if nd is CanvasItem:
			(nd as CanvasItem).queue_redraw()
	return ["近景分色 = %s" % ("on" if NearOverlay.tint_enabled else "off")]

func _cmd_help(_argv: Array) -> Array:
	var out: Array = ["可用命令（%d 个）：" % commands.size()]
	for c in commands:
		var sig := String(c["name"])
		if String(c["args"]) != "":
			sig += " " + String(c["args"])
		out.append("  %-26s %s" % [sig, String(c["help"])])
	return out

func _cmd_clear(_argv: Array) -> Array:
	clear_lines()
	return []

func _cmd_status(_argv: Array) -> Array:
	var mm := _mm()
	var p := _player()
	var ps := _ps()
	var out: Array = []
	out.append("地图   %s" % (mm.current_map_id if mm != null else "（无）"))
	var modes := "（未连接）"
	if mode_source.is_valid():
		modes = String(mode_source.call())
	elif is_inside_tree():
		modes = ", ".join(GameState.stack().map(func(m): return GameState.mode_name(m)))
	out.append("模式   %s" % modes)
	out.append("血量   %d / %d" % [int(round(float(ps.get("player_hp")))), int(round(float(ps.get("player_max_hp"))))])
	out.append("位置   %s" % (str(p.global_position) if p != null else "（无玩家）"))
	out.append("槽位   %d" % int(ps.get("current_slot")))
	return out

func _cmd_flags(_argv: Array) -> Array:
	var ps := _ps()
	var out: Array = []
	out.append("理解过   %s" % str(ps.get("understood")))
	out.append("击败过   %s" % str(ps.get("defeated")))
	var inv = ps.get("inventory")
	out.append("背包     %s" % (str(inv.ids()) if inv != null else "（无背包）"))
	var log: Array = ps.get("resolution_log")
	out.append("流水     %d 条" % log.size())
	for e in log:
		# Resolution.UNDERSTOOD == 2（NONE=0, DEFEATED=1, UNDERSTOOD=2）
		out.append("  %s  %s" % [("理解" if int(e["kind"]) == 2 else "暴算"), String(e["id"])])
	return out

func _cmd_perf(_argv: Array) -> Array:
	var bl := _bl()
	var out: Array = ["帧率   %d（最低 %d）" % [int(Engine.get_frames_per_second()), int(Performance.get_monitor(Performance.TIME_FPS))]]
	if bl != null:
		out.append("战斗   场 %d  发射器 %d  粒子 %d" % [bl._fields.size(), bl._emitters.size(), bl.particle_count()])
	out.append("对象   %d" % Performance.get_monitor(Performance.OBJECT_COUNT))
	return out

# ---------------------------------------------------------------- 地图

func _cmd_map(_argv: Array) -> Array:
	var mm := _mm()
	if mm == null:
		return ["（没有 MapManager）"]
	var out: Array = ["当前地图   %s" % mm.current_map_id]
	if mm.current_map != null:
		out.append("落点       %s" % str(mm.current_map.spawn_ids()))
	return out

func _cmd_maps(_argv: Array) -> Array:
	var reg = load("res://data/map_registry.tres")
	if reg == null:
		return ["（读不到 map_registry.tres）"]
	return ["已注册地图：%s" % str(reg.ids())]

func _cmd_goto(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：goto <map_id> [spawn]"]
	var mm := _mm()
	if mm == null:
		return ["（没有 MapManager）"]
	var spawn := String(argv[1]) if argv.size() >= 2 else "start"
	var ok: bool = mm.goto(String(argv[0]), spawn, null, 0.0)
	return ["goto %s/%s -> %s" % [String(argv[0]), spawn, "成功" if ok else "失败"]]

func _cmd_spawn(argv: Array) -> Array:
	if argv.size() < 2:
		return ["用法：spawn <x> <y>"]
	var p := _player()
	if p == null:
		return ["（没有玩家）"]
	p.global_position = Vector2(float(argv[0]), float(argv[1]))
	return ["玩家 -> %s" % str(p.global_position)]

# ---------------------------------------------------------------- 进度

func _cmd_hp(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：hp <n>"]
	var v := float(argv[0])
	_ps().set("player_hp", clampf(v, 0.0, float(_ps().get("player_max_hp"))))
	return ["血量 = %d" % int(round(float(_ps().get("player_hp"))))]

func _cmd_heal(_argv: Array) -> Array:
	var ps := _ps()
	if ps.has_method("restore_hp"):
		ps.call("restore_hp")
	else:
		ps.set("player_hp", ps.get("player_max_hp"))
	return ["血量回满 = %d" % int(round(float(ps.get("player_hp"))))]

func _cmd_give(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：give <物品 id>（可用：%s）" % str(ItemLibrary.all_ids())]
	var inv = _ps().get("inventory")
	if inv == null:
		return ["（当前数据源没有背包）"]
	var id := String(argv[0])
	if not ItemLibrary.has_item(id):
		return ["没有这件物品：%s（可用：%s）" % [id, str(ItemLibrary.all_ids())]]
	var before := int(inv.count_of(id))
	inv.add(id)
	return ["%s  ×%d -> ×%d" % [ItemLibrary.display_name_of(id), before, int(inv.count_of(id))]]

func _cmd_equip(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：equip <物品 id>（换装备 = 先 unequip 再 equip，没有替换这一步）"]
	var inv = _ps().get("inventory")
	if inv == null:
		return ["（当前数据源没有背包）"]
	var id := String(argv[0])
	if not inv.has(id):
		return ["背包里没有 %s（可用：%s）" % [id, str(inv.ids())]]
	if inv.is_equipped(id):
		return ["%s 已经穿上了" % ItemLibrary.display_name_of(id)]
	if inv.can_equip(id):
		inv.equip(id)
	else:
		return ["容量不够：已用 %d / %d，%s 还要 %d —— 先 unequip 一件再装" % [
			int(inv.used_capacity()), int(inv.equip_capacity),
			ItemLibrary.display_name_of(id), Inventory.cost_of(id)]]
	return ["已装备 %s（容量 %d/%d）" % [str(inv.equipped), int(inv.used_capacity()), int(inv.equip_capacity)]]

func _cmd_capacity(argv: Array) -> Array:
	var inv = _ps().get("inventory")
	if inv == null:
		return ["（当前数据源没有背包）"]
	if argv.is_empty():
		return ["装备容量 %d：已用 %d，剩余 %d（每件装备的占用挂在物品上）" % [
			int(inv.equip_capacity), int(inv.used_capacity()), int(inv.remaining_capacity())]]
	inv.set_capacity(int(argv[0]))
	return ["装备容量 -> %d（已用 %d，装不下的已自动脱下）" % [int(inv.equip_capacity), int(inv.used_capacity())]]

func _cmd_unequip(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：unequip <物品 id>"]
	var inv = _ps().get("inventory")
	if inv == null:
		return ["（当前数据源没有背包）"]
	var ok: bool = inv.unequip(String(argv[0]))
	return ["脱下 %s：%s" % [String(argv[0]), "成功" if ok else "它没在身上"]]

func _cmd_resolve(argv: Array) -> Array:
	if argv.size() < 2:
		return ["用法：resolve <understood|defeated> <npc_id>"]
	var ps := _ps()
	var kind := String(argv[0]).to_lower()
	var id := String(argv[1])
	if kind == "understood":
		if not ps.has_method("mark_understood"):
			return ["（当前数据源不支持）"]
		ps.call("mark_understood", id)
	elif kind == "defeated":
		if not ps.has_method("mark_defeated"):
			return ["（当前数据源不支持）"]
		ps.call("mark_defeated", id)
	else:
		return ["结局只能是 understood 或 defeated"]
	return ["%s -> %s" % [id, kind]]

func _cmd_unresolve(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：unresolve <npc_id>"]
	var id := String(argv[0])
	var ps := _ps()
	if ps.get("understood") is Dictionary:
		(ps.get("understood") as Dictionary).erase(id)
	if ps.get("defeated") is Dictionary:
		(ps.get("defeated") as Dictionary).erase(id)
	return ["已清掉 %s 的结局（流水保留）" % id]

func _cmd_reset(_argv: Array) -> Array:
	var ps := _ps()
	if ps.has_method("reset_run"):
		ps.call("reset_run")
	return ["进度已清空"]

# ---------------------------------------------------------------- 战斗

func _cmd_fight(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：fight <npc_id>"]
	var bl := _bl()
	if bl == null:
		return ["（没有战斗层）"]
	var path := "res://data/npc/%s.tres" % String(argv[0])
	if not ResourceLoader.exists(path):
		return ["找不到单位：%s" % path]
	if bl.is_active():
		bl.finish()
	bl.start_battle(load(path), [])
	# 控制台里开的战斗要立刻停住 —— 否则一边打字一边挨弹幕
	if visible:
		bl.set_tool_pause(true)
	return ["开战：%s（血量 %d）" % [String(argv[0]), int(bl.session.enemy.max_hp())]]

func _cmd_win(_argv: Array) -> Array:
	var bl := _bl()
	if bl == null or not bl.is_active():
		return ["（当前没有战斗）"]
	# 必须走**真正的胜利路径**：⟨finish()⟩ 读的是 ⟨session.end_reason⟩，
	# 直接改 hp 不会设置它，于是结算（解锁 / 掉落 / 记结局）全被跳过。
	var hits := 0
	while bl.session.running and hits < 64:
		bl.session.perform(BattleSession.Action.ATTACK, {"accuracy": 1.0})
		hits += 1
	bl.finish()
	# 战斗结束了就退出控制台：否则控制台还开着、而战斗的收尾已经解冻了世界，
	# 玩家会一边看控制台一边在地图里跑。close() 会触发 closed -> 正常解冻。
	close()
	return ["暴算 %d 次 -> 结束（%s）" % [hits, "击败" if bl.session.end_reason == BattleSession.Reason.ENEMY_DEFEATED else "未击败"]]

func _cmd_understand(_argv: Array) -> Array:
	var bl := _bl()
	if bl == null or not bl.is_active():
		return ["（当前没有战斗）"]
	bl.session.enemy.understanding = 1.0
	if not bl.session.can_understand():
		return ["理解条件不满足（前置未达成），只把 u 拉到 1"]
	bl.session.perform(BattleSession.Action.UNDERSTAND, {})
	bl.finish()
	return ["已按理解结束"]

func _cmd_battle(_argv: Array) -> Array:
	var bl := _bl()
	if bl == null or not bl.is_active():
		return ["（当前没有战斗）"]
	var s := bl.session
	return [
		"单位   %s（HP %d / %d）" % [s.definition().display_name if s.definition() != null else "?", int(round(s.enemy.hp)), int(round(s.enemy.max_hp()))],
		"理解   u=%s  寻思 %d 次  阶段 %d" % [str(snappedf(s.enemy.understanding, 0.01)), s.enemy.ponder_count, s.enemy.phase_index],
		"定格   %s   碎片剩 %d" % [str(s.frozen), s.remaining_fragments()],
		"弹幕   场 %d / 发射器 %d / 粒子 %d" % [bl._fields.size(), bl._emitters.size(), bl.particle_count()],
	]

# ---------------------------------------------------------------- 判定框

func _cmd_overlay(argv: Array) -> Array:
	return _toggle_prop(_ov(), "enabled", argv, "判定框总开关")

func _cmd_doors(argv: Array) -> Array:
	return _toggle_prop(_ov(), "show_triggers", argv, "门与触发区")

func _cmd_colliders(argv: Array) -> Array:
	return _toggle_prop(_ov(), "show_colliders", argv, "碰撞体")

func _cmd_spawns(argv: Array) -> Array:
	return _toggle_prop(_ov(), "show_spawns", argv, "落点标记")

func _cmd_agent(argv: Array) -> Array:
	return _toggle_prop(_ov(), "show_agent", argv, "玩家判定框")

# ---------------------------------------------------------------- 存档

func _cmd_save(argv: Array) -> Array:
	var ps := _ps()
	if not ps.has_method("save_game"):
		return ["（当前数据源不支持）"]
	var slot := int(argv[0]) if not argv.is_empty() else int(ps.get("current_slot"))
	if slot < 0:
		slot = 0
	var ok: bool = ps.call("save_game", slot)
	return ["存档 -> 槽位 %d：%s" % [slot, "成功" if ok else "失败"]]

func _cmd_load(argv: Array) -> Array:
	if argv.is_empty():
		return ["用法：load <槽位>"]
	var ps := _ps()
	if not ps.has_method("load_game"):
		return ["（当前数据源不支持）"]
	var ok: bool = ps.call("load_game", int(argv[0]))
	return ["读档 <- 槽位 %s：%s" % [String(argv[0]), "成功" if ok else "失败"]]

func _cmd_slots(_argv: Array) -> Array:
	var ps := _ps()
	if not ps.has_method("slot_summaries"):
		return ["（当前数据源不支持）"]
	var out: Array = []
	for s in ps.call("slot_summaries"):
		var d: Dictionary = s
		if bool(d["exists"]):
			out.append("  槽位 %d  %s  理解 %d  函数 %d  %s" % [int(d["slot"]) + 1, String(d["map"]), int(d["understood"]), int(d["functions"]), String(d["saved_at"])])
		else:
			out.append("  槽位 %d  （空）" % (int(d["slot"]) + 1))
	return out

# ---------------------------------------------------------------- 演出与流程

func _cmd_intro(_argv: Array) -> Array:
	var fd := _fd()
	if fd == null:
		return ["（没有 FlowDirector）"]
	close()
	fd.call("_play_intro")
	return []

func _cmd_death(_argv: Array) -> Array:
	var fd := _fd()
	if fd == null:
		return ["（没有 FlowDirector）"]
	close()
	fd.call("play_death")
	return []

func _cmd_menu(_argv: Array) -> Array:
	var fd := _fd()
	if fd == null:
		return ["（没有 FlowDirector）"]
	close()
	fd.call("show_main_menu")
	return []

func _cmd_quit(_argv: Array) -> Array:
	if is_inside_tree():
		get_tree().quit()
	return []
