@tool
extends McpTestSuite
## 「理解」与「暴算击败」是**两种不同的结局**，分叉要靠它区分。
##
## 用 preload 新建实例，不碰编辑器里的 autoload（坑 34）。
## 读写用 99 号槽，不碰玩家真实存档。

const ProgressScript := preload("res://core/progress.gd")
const TEST_SLOT := 99

func suite_name() -> String:
	return "resolution"

func _p() -> Node:
	return track(ProgressScript.new())

# ---------------------------------------------------------------- 两种结局分开记

func test_understood_and_defeated_are_separate() -> void:
	var p := _p()
	p.mark_understood("lim")
	assert_true(p.is_understood("lim"))
	assert_false(p.is_defeated("lim"), "理解过不等于暴算过")

	var q := _p()
	q.mark_defeated("lim")
	assert_true(q.is_defeated("lim"))
	assert_false(q.is_understood("lim"), "**暴算不算已理解** —— 这是刻意的")

func test_only_understood_counts_as_understood() -> void:
	var p := _p()
	p.mark_defeated("int_face")
	p.mark_defeated("lim")
	assert_true(p.ids_with_resolution(p.Resolution.UNDERSTOOD).is_empty(), "一个都没理解")
	assert_eq(p.ids_with_resolution(p.Resolution.DEFEATED).size(), 2)

func test_understanding_wins_when_both() -> void:
	var p := _p()
	p.mark_defeated("lim")
	p.mark_understood("lim")
	assert_eq(p.resolution_of("lim"), p.Resolution.UNDERSTOOD, "两种都发生过时，理解优先")

func test_resolution_of_none() -> void:
	var p := _p()
	assert_eq(p.resolution_of("nobody"), p.Resolution.NONE)
	assert_false(p.is_resolved("nobody"))

func test_resolutions_table() -> void:
	var p := _p()
	p.mark_understood("lim")
	p.mark_defeated("int_face")
	p.mark_defeated("partial")
	var t: Dictionary = p.resolutions()
	assert_eq(t.size(), 3)
	assert_eq(int(t["lim"]), p.Resolution.UNDERSTOOD)
	assert_eq(int(t["int_face"]), p.Resolution.DEFEATED)
	assert_eq(t.size(), p.resolutions().size())

func test_ids_with_resolution_is_sorted_and_filtered() -> void:
	var p := _p()
	p.mark_understood("i")
	p.mark_understood("lim")
	p.mark_defeated("int_face")
	var u: Array = p.ids_with_resolution(p.Resolution.UNDERSTOOD)
	assert_eq(u.size(), 2)
	assert_eq(String(u[0]), "i", "结果应排好序")
	assert_eq(String(u[1]), "lim")
	var d: Array = p.ids_with_resolution(p.Resolution.DEFEATED)
	assert_eq(d.size(), 1)
	assert_eq(String(d[0]), "int_face")

func test_reset_clears_both() -> void:
	var p := _p()
	p.mark_understood("lim")
	p.mark_defeated("int_face")
	p.reset_run()
	assert_false(p.is_understood("lim"))
	assert_false(p.is_defeated("int_face"))
	assert_eq(p.resolutions().size(), 0)

# ---------------------------------------------------------------- 结局流水（每一次都记）

func test_log_records_every_event_in_order() -> void:
	var p := _p()
	p.mark_defeated("int_face")
	p.mark_understood("lim")
	p.mark_understood("i")
	assert_eq(p.resolution_event_count(), 3)
	var u: Array = p.resolution_events_of(p.Resolution.UNDERSTOOD)
	assert_eq(u, ["lim", "i"], "按发生顺序")
	var d: Array = p.resolution_events_of(p.Resolution.DEFEATED)
	assert_eq(d, ["int_face"])
	assert_eq(String(p.last_resolution()["id"]), "i")

func test_same_unit_twice_is_logged_twice() -> void:
	var p := _p()
	p.mark_defeated("lim")
	p.mark_understood("lim")
	assert_eq(p.resolution_event_count(), 2, "「每一次」都要记 —— 字典只留最终状态")
	assert_eq(p.resolution_of("lim"), p.Resolution.UNDERSTOOD)

func test_log_survives_save() -> void:
	var p := _p()
	p.delete_save(TEST_SLOT)
	p.mark_understood("lim")
	p.mark_defeated("int_face")
	assert_true(p.save_game(TEST_SLOT))
	var q := _p()
	assert_true(q.load_game(TEST_SLOT))
	assert_eq(q.resolution_event_count(), 2)
	assert_eq(String(q.last_resolution()["id"]), "int_face")
	q.delete_save(TEST_SLOT)

func test_reset_clears_the_log() -> void:
	var p := _p()
	p.mark_understood("lim")
	p.reset_run()
	assert_eq(p.resolution_event_count(), 0)
	assert_true(p.last_resolution().is_empty())

# ---------------------------------------------------------------- 入档

func test_both_are_saved_and_loaded() -> void:
	var p := _p()
	p.delete_save(TEST_SLOT)
	p.mark_understood("lim")
	p.mark_defeated("int_face")
	assert_true(p.save_game(TEST_SLOT))

	var q := _p()
	assert_true(q.load_game(TEST_SLOT))
	assert_true(q.is_understood("lim"), "已理解要入档")
	assert_true(q.is_defeated("int_face"), "暴算击败也要入档")
	assert_eq(q.resolution_of("lim"), q.Resolution.UNDERSTOOD)
	assert_eq(q.resolution_of("int_face"), q.Resolution.DEFEATED)
	q.delete_save(TEST_SLOT)

func test_old_save_without_defeated_field_still_loads() -> void:
	# 老存档里没有 defeated 字段 —— 读进来应当是空字典而不是崩
	var p := _p()
	p.apply_dict({"understood": {"lim": true}, "last_map": "lv0_root"})
	assert_true(p.is_understood("lim"))
	assert_false(p.is_defeated("lim"))
	assert_eq(p.resolutions().size(), 1)

# ---------------------------------------------------------------- 计数器

func test_counters_bump() -> void:
	var p := _p()
	assert_eq(p.count("understood_count"), 0)
	p.bump("understood_count")
	p.bump("defeated_count")
	p.bump("defeated_count")
	assert_eq(p.count("understood_count"), 1)
	assert_eq(p.count("defeated_count"), 2)
