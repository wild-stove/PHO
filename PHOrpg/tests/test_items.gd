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

func test_equip_slots_are_three() -> void:
	var b := _bag()
	for id in ["lim", "i", "matrix", "grad"]:
		b.add(id)
	assert_true(b.equip("lim"))
	assert_true(b.equip("i"))
	assert_true(b.equip("matrix"))
	assert_eq(b.equipped_count(), 3)
	assert_false(b.has_free_slot())
	assert_false(b.equip("grad"), "槽满了要返回 false —— 让调用方去决定替换谁")
	assert_eq(b.equipped_count(), 3)

func test_equip_replacing() -> void:
	var b := _bag()
	for id in ["lim", "i", "matrix", "grad"]:
		b.add(id)
	b.equip("lim")
	b.equip("i")
	b.equip("matrix")
	assert_true(b.equip_replacing("grad", "lim"))
	assert_true(b.is_equipped("grad"))
	assert_false(b.is_equipped("lim"))
	assert_eq(b.equipped_count(), 3)
	assert_true(b.equip_replacing("grad", "i"), "已经穿着的再穿一次是幂等的")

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

func test_apply_dict_truncates_overfull_slots() -> void:
	var b := _bag()
	b.apply_dict({"items": {"a": 1, "b": 1, "c": 1, "d": 1, "e": 1},
		"equipped": ["a", "b", "c", "d", "e"]})
	assert_eq(b.equipped_count(), Inventory.EQUIP_SLOTS, "旧存档超出槽位要截掉")

func test_clear() -> void:
	var b := _bag()
	b.add("lim")
	b.equip("lim")
	b.clear()
	assert_true(b.is_empty())
	assert_eq(b.equipped_count(), 0)
