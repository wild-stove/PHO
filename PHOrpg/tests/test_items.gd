@tool
extends McpTestSuite
## 物品数据层：定义表 + 背包。**函数和碎片都是物品**，区别只在 kind。

func suite_name() -> String:
	return "items"

# ---------------------------------------------------------------- 定义表

func test_library_finds_all_ten() -> void:
	ItemLibrary.reset_cache()
	var ids := ItemLibrary.all_ids()
	assert_eq(ids.size(), 27, "第0+1关共 27 件物品（第0关11件 + 第1关16件）")
	for id in ["lim", "i", "matrix", "grad", "epsdelta", "contour", "fx82ex",
			"frag_series", "frag_diff", "frag_remainder", "frag_product",
			"fx991", "frag_damping", "frag_tension", "frag_impulse", "frag_resonance",
			"omega", "ang_mom", "non_inertial", "accel_a", "mu_roll", "coupled_omega", "theta_c",
			"delta_r", "lagrangian", "action_s", "poisson"]:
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
	assert_eq(eq, 19, "第0关7件 + 第1关12件 = 19 件装备")
	assert_eq(cs, 8, "第0关4种 + 第1关4种 = 8 件消耗品")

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
		# CASIO 历代计算器收藏线共享 CALC_ATTACK 效果，其余所有物品效果唯一
		if e != int(ItemDefinition.Effect.CALC_ATTACK):
			assert_false(seen.has(e), id + " 的效果与别人重复了")
			seen.append(e)

func test_unknown_id_degrades_to_the_id() -> void:
	ItemLibrary.reset_cache()
	assert_eq(ItemLibrary.display_name_of("nonexistent"), "nonexistent", "查不到就退回 id，不该崩")
	assert_true(ItemLibrary.get_item("nonexistent") == null)

# ---------------------------------------------------------------- 装备的持续效果
#
# 效果代码全是「从已装备现算」的纯计算，所以不需要开一场真的战斗就能测。

class FakeField:
	extends RefCounted
	var list: Array = []
	func particles() -> Array:
		return list

func _layer(inv: Inventory) -> BattleLayer:
	var bl := track(BattleLayer.new()) as BattleLayer
	bl.inventory_source = inv
	return bl

func _bullet(pos: Vector2, vel: Vector2, is_bullet: bool = true) -> GlyphParticle:
	var p := GlyphParticle.new()
	p.is_bullet = is_bullet
	p.pos = pos
	p.vel = vel
	p.alive = true
	p.age = 1.0
	p.lifetime = 10.0
	return p

func _field_with(list: Array) -> FakeField:
	var f := FakeField.new()
	f.list = list
	return f

func test_equipped_amount_only_counts_what_is_worn() -> void:
	var inv := _bag()
	inv.add("matrix")
	var bl := _layer(inv)
	assert_true(absf(bl._equipped_amount(ItemDefinition.Effect.MATRIX_REDUCE)) < 0.001, "有但没穿 = 不生效")
	inv.equip("matrix")
	assert_true(absf(bl._equipped_amount(ItemDefinition.Effect.MATRIX_REDUCE) - 0.25) < 0.001)

func test_equipped_helpers_read_each_field() -> void:
	var inv := _bag()
	inv.add("grad")
	inv.equip("grad")
	var bl := _layer(inv)
	assert_true(absf(bl._equipped_amount(ItemDefinition.Effect.GRAD_HASTE) - 0.6) < 0.001)
	assert_true(absf(bl._equipped_radius(ItemDefinition.Effect.GRAD_HASTE) - 140.0) < 0.001, "▽ 的判定半径")

func test_nothing_equipped_reads_zero() -> void:
	var bl := _layer(_bag())
	assert_true(absf(bl._equipped_amount(ItemDefinition.Effect.MATRIX_REDUCE)) < 0.001)
	assert_true(absf(bl._equipped_radius(ItemDefinition.Effect.CONTOUR_CLEAR)) < 0.001)

func test_lim_slow_pulls_nearby_bullets_back() -> void:
	var bl := _layer(_bag())
	var p := _bullet(Vector2(10.0, 0.0), Vector2(100.0, 0.0))
	bl._fields = [_field_with([p])]
	assert_eq(bl._slow_bullets_near(Vector2.ZERO, 90.0, 0.4, 0.1), 1)
	# 往回挪 vel * dt * (1 - keep) = 100 * 0.1 * 0.6 = 6
	assert_true(absf(p.pos.x - 4.0) < 0.001, "10 - 6 = 4，实得 %f" % p.pos.x)

func test_lim_slow_ignores_far_and_non_bullets() -> void:
	var bl := _layer(_bag())
	var far := _bullet(Vector2(500.0, 0.0), Vector2(100.0, 0.0))
	var deco := _bullet(Vector2(5.0, 0.0), Vector2.ZERO, false)
	bl._fields = [_field_with([far, deco])]
	assert_eq(bl._slow_bullets_near(Vector2.ZERO, 90.0, 0.4, 0.1), 0)
	assert_eq(far.pos, Vector2(500.0, 0.0), "远的弹幕不减速")
	assert_eq(deco.pos, Vector2(5.0, 0.0), "不是弹幕的东西不动")

func test_contour_clear_kills_only_what_is_inside() -> void:
	var bl := _layer(_bag())
	var near := _bullet(Vector2(10.0, 0.0), Vector2.ZERO)
	var far := _bullet(Vector2(500.0, 0.0), Vector2.ZERO)
	bl._fields = [_field_with([near, far])]
	assert_eq(bl._clear_bullets_near(Vector2.ZERO, 50.0), 1)
	assert_false(near.alive)
	assert_true(far.alive)

func test_contour_clear_with_zero_radius_does_nothing() -> void:
	var bl := _layer(_bag())
	var p := _bullet(Vector2.ZERO, Vector2.ZERO)
	bl._fields = [_field_with([p])]
	assert_eq(bl._clear_bullets_near(Vector2.ZERO, 0.0), 0)
	assert_true(p.alive, "半径 0 是「没配范围」，不该变成全屏清空")

func test_dead_bullets_are_skipped() -> void:
	var bl := _layer(_bag())
	var dead := _bullet(Vector2(5.0, 0.0), Vector2(100.0, 0.0))
	dead.alive = false
	bl._fields = [_field_with([dead])]
	assert_eq(bl._clear_bullets_near(Vector2.ZERO, 50.0), 0)
	assert_eq(bl._slow_bullets_near(Vector2.ZERO, 50.0, 0.4, 0.1), 0)

# ---------------------------------------------------------------- 分页（战斗内外共用）

const POOL := ["lim", "i", "matrix", "grad", "epsdelta", "contour",
	"frag_series", "frag_diff", "frag_remainder", "frag_product"]

func _bag_with(n: int) -> Inventory:
	var b := _bag()
	for i in range(mini(n, POOL.size())):
		b.add(POOL[i])
	return b

func test_page_size_is_four() -> void:
	assert_eq(BagView.PAGE_ROWS, 4, "需求：一页不超过四行")

func test_page_math() -> void:
	var b := _bag_with(9)
	assert_eq(BagView.total(b), 9)
	assert_eq(BagView.page_count(b), 3, "9 件 -> 4 + 4 + 1")
	assert_eq(BagView.page_of(0), 0)
	assert_eq(BagView.page_of(3), 0)
	assert_eq(BagView.page_of(4), 1)
	assert_eq(BagView.page_of(8), 2)
	assert_eq(BagView.slot_of(4), 0)
	assert_eq(BagView.slot_of(7), 3)
	assert_eq(BagView.slot_of(8), 0)

func test_rows_per_page() -> void:
	var b := _bag_with(9)
	assert_eq(BagView.rows(b, 0).size(), 4)
	assert_eq(BagView.rows(b, 1).size(), 4)
	assert_eq(BagView.rows(b, 2).size(), 1)
	assert_eq(BagView.rows(b, 9).size(), 1, "越界页码夹到最后一页")

func test_empty_bag_is_one_empty_page() -> void:
	var b := _bag()
	assert_eq(BagView.page_count(b), 1)
	assert_eq(BagView.rows(b, 0).size(), 0)
	assert_eq(BagView.page_label(b, 0), "", "只有一页就别显示页码")

func test_page_label() -> void:
	var b := _bag_with(5)
	assert_eq(BagView.page_label(b, 0), "第 1 / 2 页")
	assert_eq(BagView.page_label(b, 1), "第 2 / 2 页")

func test_row_text_joins_label_and_value() -> void:
	var b := _bag_with(1)
	var row: Dictionary = BagView.rows(b, 0)[0]
	assert_true(BagView.row_text(row).contains("lim"))
	assert_true(BagView.row_text(row).contains("×1"))

func test_null_inventory_is_tolerated() -> void:
	assert_eq(BagView.total(null), 0)
	assert_eq(BagView.rows(null, 0).size(), 0)
	assert_eq(BagView.page_count(null), 1)

# ---------------------------------------------------------------- 碎片效果

class FakeTarget:
	extends RefCounted
	var healed: float = 0.0
	var player_hp: float = 20.0
	func heal(amount: float) -> float:
		healed += amount
		return amount
	func damage(amount: float) -> void:
		player_hp = maxf(player_hp - amount, 0.0)

func _fx() -> PlayerEffects:
	return track(PlayerEffects.new()) as PlayerEffects

func test_heal_over_time_ticks_into_the_target() -> void:
	var fx := _fx()
	var t := FakeTarget.new()
	fx.apply(ItemDefinition.Effect.HEAL_OVER_TIME, 1.0, 3.0, t)
	assert_eq(fx.heal_ticks_left, 3)
	fx.tick(1.0, t)
	assert_true(absf(t.healed - 1.0) < 0.001)
	fx.tick(1.0, t)
	fx.tick(1.0, t)
	assert_true(absf(t.healed - 3.0) < 0.001)
	assert_eq(fx.heal_ticks_left, 0)
	fx.tick(1.0, t)
	assert_true(absf(t.healed - 3.0) < 0.001, "结算完就停，不会一直回")

func test_speed_effect_expires() -> void:
	var fx := _fx()
	fx.apply(ItemDefinition.Effect.SPEED_UP, 0.5, 2.0, null)
	assert_true(absf(fx.speed_multiplier() - 1.5) < 0.001)
	fx.tick(2.1, null)
	assert_true(absf(fx.speed_multiplier() - 1.0) < 0.001, "到点要归位")

func test_next_attack_bonus_is_one_shot() -> void:
	var fx := _fx()
	fx.apply(ItemDefinition.Effect.NEXT_ATTACK_UP, 2.0, 0.0, null)
	assert_true(absf(fx.peek_attack_bonus() - 2.0) < 0.001, "可以反复看")
	assert_true(absf(fx.take_attack_bonus() - 2.0) < 0.001)
	assert_true(absf(fx.take_attack_bonus()) < 0.001, "取走就没了")

func test_next_recall_double_doubles_exactly_once() -> void:
	var fx := _fx()
	var t := FakeTarget.new()
	fx.apply(ItemDefinition.Effect.NEXT_RECALL_DOUBLE, 0.0, 0.0, t)
	assert_true(fx.next_recall_double)
	var msg := fx.apply(ItemDefinition.Effect.HEAL_OVER_TIME, 1.0, 2.0, t)
	assert_true(msg.contains("5"), "连乘 2.5 倍：1 × 2.5 × 2 次 = 5，实得 " + msg)
	assert_false(fx.next_recall_double, "连乘自己会被用掉")
	var msg2 := fx.apply(ItemDefinition.Effect.HEAL_OVER_TIME, 1.0, 2.0, t)
	assert_true(msg2.contains("2"), "第二次不翻倍，实得 " + msg2)

func test_double_does_not_double_itself() -> void:
	var fx := _fx()
	var t2 := FakeTarget.new()
	fx.apply(ItemDefinition.Effect.NEXT_RECALL_DOUBLE, 0.0, 0.0, t2)
	fx.apply(ItemDefinition.Effect.NEXT_RECALL_DOUBLE, 0.0, 0.0, t2)
	assert_false(fx.next_recall_double, "连乘叠连乘触发发散后不再保留连乘状态")
	assert_true(t2.player_hp <= 0.0, "连乘叠连乘应直接令玩家归零去世")

func test_proximity_haste_feeds_speed() -> void:
	var fx := _fx()
	fx.proximity_haste = 0.25
	assert_true(absf(fx.speed_multiplier() - 1.25) < 0.001, "▽ 的贴危险加速进同一个倍率")

func test_speed_multiplier_is_clamped() -> void:
	var fx := _fx()
	fx.proximity_haste = 99.0
	assert_true(fx.speed_multiplier() <= 4.0, "再快也要有上限")
	fx.clear()
	fx.speed_bonus = -99.0
	assert_true(fx.speed_multiplier() >= 0.1, "再慢也不能倒着走")

func test_clear_and_lines() -> void:
	var fx := _fx()
	assert_true(fx.is_idle())
	fx.apply(ItemDefinition.Effect.SPEED_UP, 0.5, 3.0, null)
	fx.apply(ItemDefinition.Effect.NEXT_ATTACK_UP, 1.0, 0.0, null)
	assert_eq(fx.lines().size(), 2)
	fx.clear()
	assert_true(fx.is_idle())
	assert_eq(fx.lines().size(), 0)

func test_unimplemented_effect_says_so() -> void:
	var fx := _fx()
	var msg := fx.apply(ItemDefinition.Effect.MATRIX_REDUCE, 1.0, 0.0, null)
	assert_true(msg.contains("还没实现"), msg)
	assert_false(fx.next_recall_double, "连乘也要被用掉，不能白留")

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

func test_swapping_is_two_steps_not_one() -> void:
	var b := _bag()
	for id in ["lim", "i", "matrix"]:
		b.add(id)
	b.set_capacity(2)
	b.equip("lim")
	b.equip("i")
	# 没有「替换」这个动作：容量不够就只能先下来
	assert_false(b.equip("matrix"), "容量不够，直接穿不上")
	assert_eq(b.equipped_count(), 2, "失败的穿戴不能改变任何状态")
	assert_true(b.unequip("lim"), "先下")
	assert_true(b.equip("matrix"), "再上")
	assert_true(b.is_equipped("matrix"))
	assert_false(b.is_equipped("lim"))
	assert_eq(b.used_capacity(), 2)

func test_equipping_twice_is_idempotent() -> void:
	var b := _bag()
	b.add("lim")
	assert_true(b.equip("lim"))
	assert_true(b.equip("lim"), "已经穿着的再穿一次是幂等的")
	assert_eq(b.equipped_count(), 1)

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
