@tool
extends McpTestSuite
## M3b 测试：弹幕样式 / 发射器 / 行动碎片 / 战斗回合与伤害。

func suite_name() -> String:
	return "bullets"

# ---------------------------------------------------------------- 帮手

func _def(id: String, hp: float) -> NPCDefinition:
	var d := NPCDefinition.new()
	d.id = id
	d.display_name = id
	d.max_hp = hp
	d.attack_damage = 1.0
	d.ponder_step = 0.2
	d.ponder_lines = ["你懂了。"]
	d.ponder_options = ["错", "对"]
	d.ponder_correct = 1
	d.outro_lines = ["你进入了复平面。"]
	var r := UnderstandingRule.new()
	r.min_understanding = 0.2
	d.understand_rule = r
	return d

func _session(id: String = "int_face", hp: float = 3.0) -> BattleSession:
	return BattleSession.new(_def(id, hp), [Vector2(50.0, 0.0)])

## 返回 [field, particle]
func _bullet_at(pos: Vector2, damage: float) -> Array:
	var f := track(GlyphField.new()) as GlyphField
	var p = f.acquire()
	p.is_bullet = true
	p.damage = damage
	p.hit_radius = 10.0
	p.pos = pos
	p.home = pos
	p.lifetime = 5.0
	return [f, p]

# ---------------------------------------------------------------- 弹幕样式

func test_glyph_order() -> void:
	var pat := BulletPattern.new()
	pat.glyphs = "ABC"
	assert_eq(pat.glyph_at(0), "A")
	assert_eq(pat.glyph_at(2), "C")
	assert_eq(pat.glyph_at(3), "A", "顺序取字符应回绕")
	pat.glyph_order = BulletPattern.GlyphOrder.FIXED
	assert_eq(pat.glyph_at(2), "A")
	pat.glyph_order = BulletPattern.GlyphOrder.RANDOM
	assert_true("ABC".contains(pat.glyph_at(7)), "随机取也只能从池子里取")

func test_pattern_presets_build_motion_stacks() -> void:
	var pat := BulletPattern.new()
	assert_eq(pat.build_motions().size(), 2, "默认 LINEAR_DRAG 是两个块")
	pat.preset = BulletPattern.MotionPreset.LINEAR_DRAG_GRAVITY
	assert_eq(pat.build_motions().size(), 3)
	pat.preset = BulletPattern.MotionPreset.NONE
	assert_eq(pat.build_motions().size(), 0)

func test_emitter_directions_spread() -> void:
	var pat := BulletPattern.new()
	pat.direction = Vector2.LEFT
	assert_eq(pat.emitter_directions(1).size(), 1)
	pat.emitters = 3
	pat.spread_degrees = 60.0
	var dirs := pat.emitter_directions(3)
	assert_eq(dirs.size(), 3)
	assert_true(absf(dirs[0].angle_to(dirs[2])) > 1.0, "两端方向应有明显夹角")
	assert_true(absf(absf(dirs[1].angle_to(Vector2.LEFT))) < 0.001, "中间的应对准基准方向")

# ---------------------------------------------------------------- 发射器

func test_emitter_fires_bullets_into_field() -> void:
	var f := track(GlyphField.new()) as GlyphField
	var pat := BulletPattern.new()
	pat.glyphs = "AB"
	pat.emitters = 2
	pat.spread_degrees = 90.0
	pat.speed = 100.0
	pat.damage = 1.5
	pat.lifetime = 4.0
	var e := track(BulletEmitter.new()) as BulletEmitter
	e.pattern = pat
	e.field = f
	e.global_position = Vector2(300.0, 200.0)

	assert_eq(e.fire(), 2, "两个发射器各发一个")
	assert_eq(f.bullet_count(), 2)
	var ps := f.particles()
	assert_eq(ps[0].ch, "A")
	assert_eq(ps[1].ch, "B", "按顺序取字符")
	assert_true(ps[0].is_bullet)
	assert_true(absf(ps[0].damage - 1.5) < 0.001)
	assert_true(absf(ps[0].vel.length() - 100.0) < 0.001, "初速来自 pattern.speed")
	assert_true(absf(absf(ps[0].vel.angle_to(ps[1].vel)) - PI * 0.5) < 0.01, "90 度散布")
	assert_eq(e.emitted_count(), 2)

func test_emitter_phase_gate() -> void:
	var pat := BulletPattern.new()
	pat.phase_index = 1
	var e := track(BulletEmitter.new()) as BulletEmitter
	e.pattern = pat
	e.phase_index = 0
	assert_false(e.applies_to_phase(0), "pattern 属于阶段1，阶段0 不该发")
	e.phase_index = 1
	assert_true(e.applies_to_phase(1))
	pat.phase_index = -1
	assert_true(e.applies_to_phase(0), "-1 表示所有阶段")

# ---------------------------------------------------------------- 行动碎片

func test_fragment_pick_and_take() -> void:
	var f := ActionFragment.new(0, Vector2(10.0, 0.0))
	assert_true(f.contains(Vector2(5.0, 0.0)))
	assert_false(f.contains(Vector2(100.0, 0.0)))
	f.take()
	assert_false(f.contains(Vector2(5.0, 0.0)), "捡过的碎片不再触发")

func test_pick_freezes_opens_menu_and_closes_after_action() -> void:
	var s := _session()
	s.start()
	var opened: Array = []
	s.menu_opened.connect(func(): opened.append(true))
	assert_true(s.try_pick(Vector2(50.0, 0.0)))
	assert_true(s.frozen, "拾取碎片应定格弹幕")
	assert_eq(opened.size(), 1)
	assert_eq(s.remaining_fragments(), 0)
	assert_false(s.try_pick(Vector2(50.0, 0.0)), "同一个碎片不能捡两次")
	s.perform(BattleSession.Action.PONDER, {"choice": 1})
	assert_false(s.frozen, "执行完行动应恢复弹幕")

# ---------------------------------------------------------------- 四个行动

func test_attack_defeats_and_ends_battle() -> void:
	var s := _session("int_face", 1.0)
	s.start()
	var out := s.perform(BattleSession.Action.ATTACK)
	assert_true(s.enemy.is_defeated())
	assert_true(bool(out["ended"]), "击破后战斗应结束")
	assert_eq(int(out["reason"]), BattleSession.Reason.ENEMY_DEFEATED)
	assert_true(s.is_over())

func test_ponder_raises_understanding_and_returns_line() -> void:
	var s := _session()
	s.start()
	var out := s.perform(BattleSession.Action.PONDER, {"choice": 1})
	assert_true(absf(s.enemy.understanding - 0.2) < 0.0001)
	assert_eq(String(out["line"]), "你懂了。")

func test_understand_needs_condition_then_ends_as_understood() -> void:
	var s := _session()
	s.start()
	var bad := s.perform(BattleSession.Action.UNDERSTAND)
	assert_false(bool(bad["ended"]), "条件不够时理解无效")
	assert_true(s.running)
	s.perform(BattleSession.Action.PONDER, {"choice": 1})
	assert_true(s.can_understand())
	var good := s.perform(BattleSession.Action.UNDERSTAND)
	assert_true(bool(good["ended"]))
	assert_eq(int(good["reason"]), BattleSession.Reason.UNDERSTOOD)

func test_recall_lists_bag_items() -> void:
	var s := _session()
	s.start()
	var bag := Inventory.new()
	bag.add("lim")
	bag.add("i")
	s.inventory = bag
	var out := s.perform(BattleSession.Action.RECALL)
	assert_true(String(out["line"]).contains("lim"))
	assert_true(String(out["line"]).contains("i"))

func test_damage_scale_defaults_to_one() -> void:
	var s := _session()
	assert_true(absf(s.damage_scale - 1.0) < 0.001, "不穿减伤装备就是原伤害")

func test_damage_scale_reduces_incoming_damage() -> void:
	var s := _session()
	s.start()
	s.damage_scale = 0.5
	var made := _bullet_at(Vector2.ZERO, 2.0)
	var f: GlyphField = made[0]
	var dmg := s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), f.particles())
	assert_true(absf(dmg - 1.0) < 0.001, "2 点减半 = 1，实得 %f" % dmg)

func test_damage_scale_zero_makes_you_untouchable() -> void:
	var s := _session()
	s.start()
	s.damage_scale = 0.0
	var made := _bullet_at(Vector2.ZERO, 2.0)
	var f: GlyphField = made[0]
	var dmg := s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), f.particles())
	assert_true(absf(dmg) < 0.001, "倍率 0 就不该掉血")
	assert_false(bool(made[1].alive) if made.size() > 1 else false, "但弹幕照常被吃掉")

# ---------------------------------------------------------------- 伤害

func test_hit_test_damages_and_consumes_bullet() -> void:
	var s := _session()
	s.start()
	var made := _bullet_at(Vector2.ZERO, 2.0)
	var f: GlyphField = made[0]
	var p = made[1]
	var dmg := s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), f.particles())
	assert_true(absf(dmg - 2.0) < 0.001, "命中应结算 2 点伤害")
	assert_true(absf(s.player_hp - (s.player_max_hp - 2.0)) < 0.001, "玩家血量应扣 2")
	assert_false(p.alive, "命中的弹幕应被消耗")
	assert_true(s.is_invulnerable())

func test_invuln_blocks_second_hit_then_recovers() -> void:
	var s := _session()
	s.start()
	var a := _bullet_at(Vector2.ZERO, 2.0)
	s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), (a[0] as GlyphField).particles())
	var b := _bullet_at(Vector2.ZERO, 2.0)
	var dmg := s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), (b[0] as GlyphField).particles())
	assert_true(absf(dmg) < 0.001, "无敌帧内不再受伤")
	assert_true(absf(s.player_hp - (s.player_max_hp - 2.0)) < 0.001, "血量不再变化")
	s.tick(s.invuln_time + 0.01)
	var c := _bullet_at(Vector2.ZERO, 1.0)
	var dmg2 := s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), (c[0] as GlyphField).particles())
	assert_true(absf(dmg2 - 1.0) < 0.001, "无敌帧过去后恢复受伤")

func test_hit_test_ignores_decorations_and_far_bullets() -> void:
	var s := _session()
	s.start()
	var f := track(GlyphField.new()) as GlyphField
	var deco = f.acquire()
	deco.pos = Vector2.ZERO
	deco.lifetime = 5.0
	var far = f.acquire()
	far.is_bullet = true
	far.damage = 3.0
	far.hit_radius = 6.0
	far.pos = Vector2(500.0, 0.0)
	far.lifetime = 5.0
	var dmg := s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), f.particles())
	assert_true(absf(dmg) < 0.001, "装饰粒子与远处弹幕都不该伤人")
	assert_true(far.alive, "没命中的弹幕还在")

func test_frozen_battle_does_not_resolve_damage() -> void:
	var s := _session()
	s.start()
	s.try_pick(Vector2(50.0, 0.0))
	var m := _bullet_at(Vector2.ZERO, 5.0)
	var dmg := s.hit_test(Vector2.ZERO, Vector2(7.0, 18.0), (m[0] as GlyphField).particles())
	assert_true(absf(dmg) < 0.001, "弹幕定格时不结算伤害")

func test_player_death_ends_battle() -> void:
	var s := _session()
	s.start()
	s.player_hp = 1.0
	s.apply_damage(999.0)
	assert_true(s.is_over())
	assert_eq(s.end_reason, BattleSession.Reason.PLAYER_DEFEATED)

func test_status_rows_player_first() -> void:
	var s := _session()
	s.start()
	var rows := s.status_rows()
	assert_eq(rows.size(), 2)
	assert_true(bool(rows[0]["is_player"]), "玩家始终第一行")
	assert_eq(String(rows[0]["name"]), "你")
