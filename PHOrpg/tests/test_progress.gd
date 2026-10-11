@tool
extends McpTestSuite
## Core 模块测试：全局进度的事实层与序列化。

const ProgressScript := preload("res://core/progress.gd")

var p

func suite_name() -> String:
	return "progress"

func setup() -> void:
	p = track(ProgressScript.new())

func teardown() -> void:
	p = null

func test_function_library_is_idempotent() -> void:
	assert_true(p.add_function("lim"))
	assert_false(p.add_function("lim"), "重复收集应返回 false")
	assert_eq(p.collected_functions.size(), 1)
	assert_true(p.has_function("lim"))

func test_understood_flag() -> void:
	assert_false(p.is_understood("int_face"))
	p.mark_understood("int_face")
	assert_true(p.is_understood("int_face"))

func test_bump_and_count() -> void:
	assert_eq(p.count("ponder"), 0)
	assert_eq(p.bump("ponder"), 1)
	assert_eq(p.bump("ponder", 2), 3)
	assert_eq(p.count("ponder"), 3)

func test_weight_accumulates() -> void:
	p.add_weight("A", 0.5)
	p.add_weight("A", 0.25)
	p.add_weight("B", 1.0)
	assert_true(is_equal_approx(p.weight("A"), 0.75))
	assert_true(is_equal_approx(p.weight("B"), 1.0))

func test_dict_roundtrip() -> void:
	p.mark_understood("lim")
	p.add_function("i")
	p.bump("ponder", 4)
	p.add_weight("C", 2.0)
	var snap: Dictionary = p.to_dict()
	p.reset_run()
	assert_false(p.is_understood("lim"))
	p.apply_dict(snap)
	assert_true(p.is_understood("lim"))
	assert_true(p.has_function("i"))
	assert_eq(p.count("ponder"), 4)
	assert_true(is_equal_approx(p.weight("C"), 2.0))

func test_reset_run_clears_everything() -> void:
	p.mark_understood("x")
	p.add_function("y")
	p.bump("z")
	p.add_weight("w", 1.0)
	p.understanding = 0.9
	p.reset_run()
	assert_true(p.understood.is_empty())
	assert_true(p.collected_functions.is_empty())
	assert_true(p.reach.is_empty())
	assert_true(p.ending_weights.is_empty())
	assert_true(is_equal_approx(p.understanding, 0.0))