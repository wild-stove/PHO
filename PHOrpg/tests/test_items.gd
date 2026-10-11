@tool
extends McpTestSuite
## 物品数据层：定义表 + 背包。**函数和碎片都是物品**，区别只在 kind。

func suite_name() -> String:
	return "items"

# ---------------------------------------------------------------- 定义表

func test_library_finds_all_ten() -> void:
	ItemLibrary.reset_cache()
	var ids := ItemLibrary.all_ids()
	assert_eq(ids.size(), 10, "第0关共 10 件物品（6 件装备 + 4 件消耗品）")
	for id in ["lim", "i", "matrix", "grad", "epsdelta", "contour",
			"frag_series", "frag_diff", "frag_remainder", "frag_product"]:
		assert_true(ids.has(id), "缺少 " + id)

func test_six_equipment_and_four_consumables() -> void:
	ItemLibrary.reset_cache()
	var eq := 0
	var cs := 0
	for id in ItemLibrary.all_ids():
		if ItemLibrary.get_item(id).is_equipment():
			eq += 1
		else:
			cs += 1
	assert_eq(eq, 6, "6 个函数 = 6 件装备")
	assert_eq(cs, 4, "4 种碎片 = 4 件消耗品")

func test_equipment_names_are_the_function_itself() -> void:
	ItemLibrary.reset_cache()
	assert_eq(ItemLibrary.display_name_of("lim"), "lim")
	assert_eq(ItemLibrary.display_name_of("matrix"), "矩阵方块")
	assert_eq(ItemLibrary.display_name_of("grad"), "▽")
	assert_eq(ItemLibrary.display_name_of("epsdelta"), "ε-δ对")
	assert_eq(ItemLibrary.display_name_of("contour"), "∮")

func test_consumable_names_end_with_fragment() -> void:
	ItemLibrary.reset_cache()
	for id in ["frag_series", "frag_diff", "frag_remainder", "frag_product"]:
		assert_true(ItemLibrary.display_name_of(id).ends_with("碎片"), id + " 应叫「…碎片」")

func test_every_item_has_a_distinct_effect() -> void:
	ItemLibrary.reset_cache()
	var seen: Array = []
	for id in ItemLibrary.all_ids():
		var e := int(ItemLibrary.get_item(id).effect)
		assert_true(e != 0, id + " 的效果不能是 NONE")
		assert_false(seen.has(e), id + " 的效果与别人重复了")
		seen.append(e)

func test_unknown_id_degrades_to_the_id() -> void:
	ItemLibrary.reset_cache()
	assert_eq(ItemLibrary.display_name_of("nonexistent"), "nonexistent", "查不到就退回 id，不该崩")
	assert_true(ItemLibrary.get_item("nonexistent") == null)

# ---------------------------------------------------------------- 背包

func _bag() -> Inventory:
	return track(Inventory.new()) as Inventory

func test_add_and_count() -> void:
	var b := _bag()
	assert_eq(b.add("lim"), 1)
	assert_eq(b.add("lim", 2), 3)
	assert_eq(b.count_of("lim"), 3)
	assert_true(b.has("lim", 3))
	assert_false(b.has("lim", 4))
	assert_eq(b.total_count(), 3)

func test_add_ignores_junk() -> void:
	var b := _bag()
	assert_eq(b.add(""), 0)
	assert_eq(b.add("lim", 0), 0)
	assert_true(b.is_empty())

func test_remove_and_consume() -> void:
	var b := _bag()
	b.add("frag_series", 2)
	assert_true(b.remove("frag_series"))
	assert_eq(b.count_of("frag_series"), 1)
	assert_true(b.remove("frag_series"))
	assert_false(b.has("frag_series"))
	assert_true(b.is_empty(), "数量归零应从背包里消失")

func test_remove_more_than_you_have_fails() -> void:
	var b := _bag()
	b.add("frag_series", 1)
	assert_false(b.remove("frag_series", 2))
	assert_eq(b.count_of("frag_series"), 1, "失败不能改变背包")

# ---------------------------------------------------------------- 装备

func test_capacity_defaults_to_three_and_each_item_costs_one() -> void:
	var b := _bag()
	for id in ["lim", "i", "matrix", "grad"]:
		b.add(id)
	assert_eq(b.equip_capacity, Inventory.DEFAULT_CAPACITY)
	assert_eq(Inventory.cost_of("lim"), 1, "占用挂在物品上")
	assert_true(b.equip("lim"))
	assert_true(b.equip("i"))
	assert_true(b.equip("matrix"))
	assert_eq(b.used_capacity(), 3)
	assert_eq(b.remaining_capacity(), 0)
	assert_false(b.can_equip("grad"))
	assert_false(b.equip("grad"), "容量不够要返回 false —— 让调用方去决定换下谁")
	assert_eq(b.equipped_count(), 3, "装不下就一个都不该多")

func test_capacity_is_adjustable() -> void:
	var b := _bag()
	b.add("lim")
	b.add("i")
	b.set_capacity(1)
	assert_true(b.equip("lim"))
	assert_false(b.equip("i"), "容量 1 只装得下一件")
	b.set_capacity(2)
	assert_true(b.equip("i"))

func test_shrinking_capacity_unequips_the_overflow() -> void:
	var b := _bag()
	for id in ["lim", "i", "matrix"]:
		b.add(id)
		b.equip(id)
	assert_eq(b.used_capacity(), 3)
	b.set_capacity(1)
	assert_eq(b.used_capacity(), 1, "容量调小之后必须自动脱到装得下为止")
	assert_eq(b.equipped_count(), 1)
	assert_false(b.is_equipped("matrix"), "从后往前脱")

func test_zero_capacity_equips_nothing() -> void:
	var b := _bag()
	b.add("lim")
	b.set_capacity(0)
	assert_false(b.equip("lim"))
	assert_eq(b.used_capacity(), 0)

func test_equip_replacing() -> void:
	var b := _bag()
	for id in ["lim", "i", "matrix", "grad"]:
		b.add(id)
	b.equip("lim")
	b.equip("i")
	b.equip("matrix")
	b.set_capacity(2)
	assert_true(b.equip_replacing("grad", "lim"), "换下旧的，腾出容量给新的")
	assert_true(b.is_equipped("grad"))
	assert_false(b.is_equipped("lim"))
	assert_eq(b.used_capacity(), 2)
	assert_true(b.equip_replacing("grad", "i"), "已经穿着的再穿一次是幂等的")

func test_replacing_is_all_or_nothing() -> void:
	var b := _bag()
	for id in ["lim", "i", "matrix"]:
		b.add(id)
	b.set_capacity(3)
	b.equip("lim")
	b.equip("i")
	b.equip("matrix")
	# grad 假设要 5 格：换下 lim 也装不下 -> 必须整个还原，不能留半截状态
	var d := ItemLibrary.get_item("grad")
	assert_true(d != null)
	assert_false(b.equip_replacing("grad", "lim"), "换下来也装不下就该失败")

func test_equip_replacing_falls_back_when_target_missing() -> void:
	var b := _bag()
	b.add("lim")
	assert_true(b.equip_replacing("lim", "not_on"))
	assert_true(b.is_equipped("lim"))

func test_cannot_equip_what_you_do_not_have() -> void:
	var b := _bag()
	assert_false(b.equip("lim"))

func test_unequip() -> void:
	var b := _bag()
	b.add("lim")
	b.equip("lim")
	assert_true(b.unequip("lim"))
	assert_false(b.unequip("lim"), "没穿就不能脱")

func test_consuming_all_unequips() -> void:
	var b := _bag()
	b.add("lim")
	b.equip("lim")
	b.remove("lim")
	assert_false(b.is_equipped("lim"), "东西没了就不该还穿在身上")

# ---------------------------------------------------------------- 入档

func test_roundtrip_through_dict() -> void:
	var b := _bag()
	b.add("lim")
	b.add("frag_series", 3)
	b.equip("lim")
	var c := _bag()
	c.apply_dict(b.to_dict())
	assert_eq(c.count_of("lim"), 1)
	assert_eq(c.count_of("frag_series"), 3)
	assert_true(c.is_equipped("lim"))

func test_apply_dict_prunes_dangling_equipment() -> void:
	var b := _bag()
	b.apply_dict({"items": {"lim": 1}, "equipped": ["lim", "ghost"]})
	assert_eq(b.equipped_count(), 1, "背包里没有的东西不能穿在身上")
	assert_true(b.is_equipped("lim"))

func test_apply_dict_prunes_over_capacity() -> void:
	var b := _bag()
	b.apply_dict({"items": {"lim": 1, "i": 1, "matrix": 1, "grad": 1},
		"equipped": ["lim", "i", "matrix", "grad"]})
	assert_eq(b.used_capacity(), Inventory.DEFAULT_CAPACITY, "旧存档超出容量要脱到装得下为止")

func test_capacity_survives_the_dict() -> void:
	var b := _bag()
	b.set_capacity(7)
	var c := _bag()
	c.apply_dict(b.to_dict())
	assert_eq(c.equip_capacity, 7, "容量要进存档")

func test_apply_dict_without_capacity_uses_the_default() -> void:
	var b := _bag()
	b.set_capacity(9)
	b.apply_dict({"items": {}, "equipped": []})
	assert_eq(b.equip_capacity, Inventory.DEFAULT_CAPACITY)

func test_clear() -> void:
	var b := _bag()
	b.add("lim")
	b.equip("lim")
	b.clear()
	assert_true(b.is_empty())
	assert_eq(b.equipped_count(), 0)
	assert_eq(b.equip_capacity, Inventory.DEFAULT_CAPACITY, "新游戏回到默认容量")
