@tool
extends McpTestSuite
## 玩家血量是**全局且入档**的 —— 战斗之间延续，存档点负责回满。
##
## 用 preload 新建 Progress 实例（编辑器里 autoload 是占位实例，坑 34/39），
## 读写用 99 号槽。BattleSession 的真源通过 player_state 注入，测试不碰 autoload。

const ProgressScript := preload("res://core/progress.gd")
const TEST_SLOT := 99

class FakePlayer:
	extends RefCounted
	var player_max_hp: float = 5.0
	var player_hp: float = 5.0

func suite_name() -> String:
	return "player_hp"

func _p() -> Node:
	return track(ProgressScript.new())

func _session(state: Object) -> BattleSession:
	var s := track(BattleSession.new(null, [])) as BattleSession
	s.player_state = state
	return s

# ---------------------------------------------------------------- Progress

func test_default_is_full() -> void:
	var p := _p()
	assert_true(absf(p.player_max_hp - 20.0) < 0.001)
	assert_true(absf(p.player_hp - 20.0) < 0.001)
	assert_false(p.is_player_down())

func test_restore_hp() -> void:
	var p := _p()
	p.player_hp = 1.0
	p.restore_hp()
	assert_true(absf(p.player_hp - p.player_max_hp) < 0.001)

func test_heal_clamps_to_max_and_ignores_negative() -> void:
	var p := _p()
	p.player_hp = 15.0
	p.heal(20.0)
	assert_true(absf(p.player_hp - 20.0) < 0.001, "不能超过上限")
	p.player_hp = 1.0
	p.heal(-3.0)
	assert_true(absf(p.player_hp - 1.0) < 0.001, "负治疗无效")

func test_is_player_down() -> void:
	var p := _p()
	p.player_hp = 0.0
	assert_true(p.is_player_down())

func test_new_game_restores_full_hp() -> void:
	var p := _p()
	p.player_hp = 0.0
	p.reset_run()
	assert_true(absf(p.player_hp - p.player_max_hp) < 0.001)

func test_hp_goes_into_the_save() -> void:
	var p := _p()
	p.delete_save(TEST_SLOT)
	p.player_hp = 2.0
	assert_true(p.save_game(TEST_SLOT))
	var q := _p()
	assert_true(q.load_game(TEST_SLOT))
	assert_true(absf(q.player_hp - 2.0) < 0.001, "血量要入档")
	q.delete_save(TEST_SLOT)

func test_old_save_without_hp_field_defaults_to_full() -> void:
	var p := _p()
	p.apply_dict({"understood": {}})
	assert_true(absf(p.player_hp - 20.0) < 0.001, "老存档没有血量字段 -> 满血")

# ---------------------------------------------------------------- BattleSession 写穿

func test_damage_writes_through_to_the_shared_state() -> void:
	var fake := FakePlayer.new()
	var s := _session(fake)
	s.start()
	s.apply_damage(2.0)
	assert_true(absf(fake.player_hp - 3.0) < 0.001, "伤害要写进共享状态")

func test_next_battle_does_not_refill() -> void:
	var fake := FakePlayer.new()
	var a := _session(fake)
	a.start()
	a.apply_damage(3.0)
	var b := _session(fake)
	b.start()
	assert_true(absf(b.player_hp - 2.0) < 0.001, "**下一场战斗不该回满血** —— 这就是原来的 bug")

func test_healing_at_a_save_point_then_next_battle_is_full() -> void:
	var fake := FakePlayer.new()
	var a := _session(fake)
	a.start()
	a.apply_damage(4.0)
	fake.player_hp = fake.player_max_hp      # 存档点回满
	var b := _session(fake)
	b.start()
	assert_true(absf(b.player_hp - 5.0) < 0.001)

func test_player_down_ends_the_battle() -> void:
	var fake := FakePlayer.new()
	fake.player_hp = 1.0
	var s := _session(fake)
	s.start()
	s.apply_damage(999.0)
	assert_true(s.is_over())
	assert_eq(s.end_reason, BattleSession.Reason.PLAYER_DEFEATED)
	assert_true(fake.player_hp <= 0.0, "血量归零要写回共享状态")

# ---------------------------------------------------------------- 不注入时自给自足

func test_without_injection_it_still_works() -> void:
	var s := track(BattleSession.new(null, [])) as BattleSession
	s.start()
	assert_true(absf(s.player_hp - 20.0) < 0.001)
	s.apply_damage(2.0)
	assert_true(absf(s.player_hp - 18.0) < 0.001)

func test_uninjected_sessions_do_not_share() -> void:
	var a := track(BattleSession.new(null, [])) as BattleSession
	var b := track(BattleSession.new(null, [])) as BattleSession
	a.start()
	b.start()
	a.apply_damage(3.0)
	assert_true(absf(a.player_hp - 17.0) < 0.001)
	assert_true(absf(b.player_hp - 20.0) < 0.001, "没注入时各管各的")
