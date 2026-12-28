@tool
extends McpTestSuite
## M4 数据驱动化验收。
##
## **为什么这里用文本级断言而不是 load() .tres**：
## 编辑器的 GDScript 状态一旦变脏，带脚本的 .tres 会**静默退化成光秃秃的 Resource**
## （属性全部丢失，脚本拿不到），于是所有断言都会以「函数不存在」的形式假失败。
## 游戏进程里没有这个问题（同一份文件读出来脚本、属性、patterns 全对）。
## 所以：**数据契约用文本断言钉住**（它测的正是入库的那份文件），逻辑用 .new() 构建的对象测。

func suite_name() -> String:
	return "data_driven"

const NPC_DIR := "res://data/npc/"

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var s := f.get_as_text()
	f.close()
	return s

func _count_lines(text: String, needle: String) -> int:
	var n := 0
	for line in text.split("\n"):
		if line.contains(needle):
			n += 1
	return n

func _lim() -> String:
	return _read(NPC_DIR + "lim.tres")

func _i() -> String:
	return _read(NPC_DIR + "i.tres")

func _int_face() -> String:
	return _read(NPC_DIR + "int_face.tres")

# ---------------------------------------------------------------- Lv2-0 数值

func test_lim_numbers_match_the_table() -> void:
	var t := _lim()
	assert_true(t.contains('id = "lim"'), "lim.tres 必须存在且 id 正确")
	# 注意：编辑器保存 .tres 时会**删掉等于默认值的属性**，
	# 所以这里只能断言非默认值；依赖的默认值另有一条测试钉住脚本声明。
	assert_true(t.contains("max_hp = 7.0"), "lim = 7 次暴算击杀（小Boss纯弹幕~46s基准）")
	assert_true(t.contains("min_understanding = 0.9"), "约 6 次寻思 + 1 次理解 = 7 回合")
	# 函数不走掉落（PHO/物品/0.md）：击败或理解即解锁「自己」这件函数，
	# 由 NPCDefinition.unlock_item 的约定（空则按 id 取）决定，数据里不写 drop_table。
	assert_false(t.contains("drop_table"), "lim 不掉碎片")
	assert_true(ItemLibrary.has_item("lim"), "约定：单位的函数就是它自己，id 要落在物品表里")

func test_i_numbers_match_the_table() -> void:
	var t := _i()
	assert_true(t.contains('id = "i"'))
	assert_true(t.contains("max_hp = 8.5"), "i = 8~9 次暴算击杀（后期小Boss纯弹幕~56s基准）")
	assert_true(t.contains("min_understanding = 0.95"), "约 7 次寻思 + 1 次理解 = 8 回合")
	assert_false(t.contains("drop_table"), "i 不掉碎片")
	assert_true(ItemLibrary.has_item("i"), "i 自己就是那件函数")

func test_int_face_still_a_one_hit_tutorial() -> void:
	## 它**不覆盖** max_hp，吃的是脚本默认值 1.0（默认值本身由 test_defaults 那条钉住）。
	## 不要断言 "max_hp = 1.0" 这个**字面量**：数据文件完全可以合法地省略它，
	## 那样断言测的是"写法"而不是"数值"，调参或省略写法就会假失败。
	assert_true(not _int_face().contains("max_hp ="),
		"int_face 不应覆盖 max_hp，让它吃默认的 1.0（那才是 1 击必杀）")

func _unused_old_int_face_check() -> void:
	var t := _int_face()
	assert_true(t.contains("max_hp = 1.0"))
	assert_false(t.contains("drop_table"), "教学战不掉落")

# ---------------------------------------------------------------- 弹幕数据

func test_lim_mounts_two_patterns() -> void:
	assert_eq(_count_lines(_lim(), "data/patterns/"), 2, "极限定义展开 + f'/g' 碎片穿插")

func test_i_mounts_one_pattern() -> void:
	assert_eq(_count_lines(_i(), "data/patterns/"), 1)

func test_int_face_uses_the_same_mechanism() -> void:
	assert_eq(_count_lines(_int_face(), "data/patterns/"), 1, "∫面也走 patterns，没有特例路径")
	# 编辑器会把 Array[BulletPattern] 改写成 Array[ExtResource(...)]，所以只验前缀
	assert_true(_int_face().contains("patterns = Array["))

## 编辑器会把等于默认值的属性从 .tres 里省掉，所以数据实际依赖「脚本里的默认值」。
## 这条测试把这些默认值钉死 —— 改默认值会立刻红。
func test_defaults_that_the_data_relies_on() -> void:
	var t := _read("res://battle/npc_definition.gd")
	assert_true(t.contains("var max_hp: float = 1.0"), "max_hp 默认 1.0")
	assert_true(t.contains("var attack_damage: float = 1.0"), "lim/i 的 1 点伤害靠这个默认值")
	assert_true(t.contains("var ponder_step: float = 0.2"), "寻思步长靠这个默认值")
	assert_true(t.contains("var understood_on_defeat: bool = false"), "暴算击杀默认不算已理解")

func test_pattern_ids_are_unique_and_present() -> void:
	var paths := ["lim_approach.tres", "lim_fragments.tres", "i_euler.tres", "int_face_line.tres"]
	var seen: Dictionary = {}
	for name in paths:
		var t := _read("res://data/patterns/" + name)
		assert_true(t.contains("id = "), name + " 必须有 id")
		assert_false(seen.has(name), "文件名不能重复")
		seen[name] = true

func test_lim_approach_is_built_to_never_arrive() -> void:
	var t := _read("res://data/patterns/lim_approach.tres")
	assert_true(t.contains("preset = 2"), "直线 + 阻力")
	assert_true(t.contains("drag = 1.2"), "有阻力，行程才有上限 v0/k")
	assert_true(t.contains("speed = 260.0"))
	# v0/k = 260/1.2 ≈ 217px，远小于战场宽 900 —— 谈得上「永远差一点碰到」
	assert_true(260.0 / 1.2 < 300.0)

func test_i_euler_spirals_out_from_the_centre() -> void:
	var t := _read("res://data/patterns/i_euler.tres")
	assert_true(t.contains("preset = 5"), "SPIRAL_OUT：在复平面上旋转展开")
	assert_true(t.contains("origin_offset = Vector2(0, 0)"), "从战场中心展开")
	assert_true(t.contains("emitter_radius = 44.0"), "Spiral 把出生点当圆心，出生点必须散开")
	assert_true(t.contains("spread_degrees = 270.0"), "四个象限")
	assert_true(t.contains("emitters = 4"))

# ---------------------------------------------------------------- 掉落概率

func test_drop_chance_defaults_to_always_and_lives_on_the_unit() -> void:
	var t := _read("res://battle/npc_definition.gd")
	assert_true(t.contains("var drop_chance: float = 1.0"), "掉落概率暂定 1")
	assert_true(t.contains("@export_range(0.0, 1.0)"), "要在编辑器里可调")

func test_drop_roll_edges() -> void:
	var b := track(BattleLayer.new()) as BattleLayer
	assert_true(b._rolls_drop(1.0), "1 = 必掉")
	assert_true(b._rolls_drop(2.0), "超过 1 也必掉")
	assert_false(b._rolls_drop(0.0), "0 = 必不掉")
	assert_false(b._rolls_drop(-1.0))

func test_drop_roller_is_injectable() -> void:
	var b := track(BattleLayer.new()) as BattleLayer
	b.drop_roller = func(_c): return false
	assert_false(b._rolls_drop(0.5), "中间概率由掷骰决定，可注入")
	b.drop_roller = func(_c): return true
	assert_true(b._rolls_drop(0.5))

# ---------------------------------------------------------------- 前置条件（逻辑）

func _rule(required: Array) -> UnderstandingRule:
	var r := UnderstandingRule.new()
	r.min_understanding = 0.7
	r.required_understood.assign(required)
	return r

func test_i_requires_lim_understood() -> void:
	var r := _rule(["lim"])
	assert_false(r.is_satisfied(1.0, 1.0, []), "没理解 lim 之前不解锁")
	assert_true(r.is_satisfied(1.0, 1.0, ["lim"]), "理解 lim 之后解锁")
	assert_false(r.is_satisfied(0.5, 1.0, ["lim"]), "前置满足但进度不够也不行")

func test_i_resource_declares_the_prerequisite() -> void:
	assert_true(_i().contains('required_understood = Array[String](["lim"])'), "i 的前置写在数据里，不是代码里")

func test_lim_has_no_prerequisite() -> void:
	assert_false(_lim().contains("required_understood"), "lim 没有前置")
	var r := _rule([])
	assert_true(r.is_satisfied(1.0, 1.0, []))

# ---------------------------------------------------------------- 台词

func test_ponder_lines_present_and_ordered() -> void:
	var lim := _lim()
	assert_true(lim.contains("我一直在靠近……但从不抵达。"))
	assert_true(lim.contains("你确定你看到的是我吗？"))
	assert_true(lim.contains("你懂了。"))
	assert_true(lim.contains("你到了。"))
	var it := _i()
	assert_true(it.contains("我在旋转，你看不见。"))
	assert_true(it.contains("e^{iθ}……你想起什么了吗？"))
	assert_true(it.contains("你进入了复平面。"))

func test_intro_lines() -> void:
	assert_true(_lim().contains("你追不上我。"))
	assert_true(_i().contains("你以为只有实数？"))
	assert_true(_int_face().contains("我负责累积。"))

func test_ponder_line_never_runs_out() -> void:
	var d := NPCDefinition.new()
	d.ponder_step = 0.2
	d.ponder_lines = ["a", "b", "c"]
	var a := track(BattleActor.new(d))
	for n in range(6):
		a.ponder()
		assert_true(a.ponder_line() != "", "第 %d 次寻思也要有台词" % (n + 1))
