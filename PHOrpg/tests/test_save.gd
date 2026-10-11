@tool
extends McpTestSuite
## 存档：槽位读写 + 读/存两种模式的窗口行为。
##
## 两个刻意做法：
##   1. 用 preload 新建 Progress 实例，**不碰全局 autoload** —— 编辑器里的 autoload
##      可能还在跑旧脚本（改完脚本不重启编辑器就会这样，实机正常但编辑器测试会炸）。
##      M0 的 test_progress.gd 一直用这个办法，所以它从来没受影响。
##   2. 读写测试用 99 号槽（slot_summaries 只覆盖 0..SLOT_COUNT-1），不碰玩家真实存档。

const ProgressScript := preload("res://core/progress.gd")
const TEST_SLOT := 99

func suite_name() -> String:
	return "save"

func _progress() -> Node:
	return track(ProgressScript.new())

func test_roundtrip_in_a_scratch_slot() -> void:
	var p := _progress()
	p.delete_save(TEST_SLOT)
	p.reset_run()
	# 走正规 API：collected_functions 是 Array[String]，直接赋无类型数组会报错（坑 25 同族）
	p.mark_understood("int_face")
	p.add_function("lim")
	p.last_map = "lv0_root"
	p.last_spawn = "start"
	assert_true(p.save_game(TEST_SLOT), "存档应成功")

	var s: Dictionary = p.slot_summary(TEST_SLOT)
	assert_true(bool(s["exists"]))
	assert_eq(String(s["map"]), "lv0_root")
	assert_eq(int(s["understood"]), 1)
	assert_eq(int(s["functions"]), 1)
	assert_true(String(s["saved_at"]) != "", "应记下时间戳")

	p.reset_run()
	assert_true(p.load_game(TEST_SLOT))
	assert_true(p.is_understood("int_face"))
	assert_true(p.has_function("lim"))
	assert_eq(p.last_map, "lv0_root")
	assert_eq(p.current_slot, TEST_SLOT)
	p.delete_save(TEST_SLOT)

func test_missing_slot_behaviour() -> void:
	var p := _progress()
	p.delete_save(TEST_SLOT)
	assert_false(p.has_save(TEST_SLOT))
	assert_false(p.load_game(TEST_SLOT), "读不存在的槽应失败")
	assert_false(p.delete_save(TEST_SLOT), "删不存在的槽应返回 false")
	assert_false(bool(p.slot_summary(TEST_SLOT)["exists"]))

func test_slot_summaries_covers_all_slots() -> void:
	var p := _progress()
	assert_eq(p.slot_summaries().size(), p.SLOT_COUNT)

# ---------------------------------------------------------------- 窗口

func _fake_summaries() -> Array:
	return [
		{"slot": 0, "exists": false, "map": "", "understood": 0, "functions": 0, "saved_at": ""},
		{"slot": 1, "exists": true, "map": "lv0_root", "understood": 2, "functions": 3, "saved_at": "2026-01-01 00:00:00"},
		{"slot": 2, "exists": false, "map": "", "understood": 0, "functions": 0, "saved_at": ""},
	]

func _window(mode: int) -> SaveSelect:
	var w := track(SaveSelect.new()) as SaveSelect
	w.mode = mode
	var data := _fake_summaries()
	w.summary_source = func(): return data.duplicate(true)
	w._ready()
	w.refresh()
	return w

func test_save_mode_allows_empty_slots() -> void:
	var w := _window(SaveSelect.Mode.SAVE)
	assert_eq(w.title, "存档")
	assert_eq(String(w.header_lines()[0]), "存到哪个槽位？")
	assert_eq(w.row_count(), 4, "3 槽位 + 返回")
	assert_true(w.row_enabled(0), "存档模式下空槽位也能选（新建）")
	assert_true(w.row_enabled(2))
	assert_true(String(w.row_label(1)).contains("lv0_root"), "有内容的槽应显示摘要")
	assert_eq(w.row_label(w.row_count() - 1), "← 返回")
	assert_true(w.row_enabled(w.row_count() - 1))

func test_load_mode_disables_empty_slots() -> void:
	var w := _window(SaveSelect.Mode.LOAD)
	assert_eq(w.title, "读取存档")
	assert_eq(String(w.header_lines()[0]), "选择一个槽位读取")
	assert_false(w.row_enabled(0), "读档模式下空槽位不可选")
	assert_true(w.row_enabled(1))
	assert_false(w.row_enabled(2))
	assert_eq(w.first_enabled(), 1, "光标应直接落在唯一有内容的槽位")

func test_back_row_emits_cancelled() -> void:
	var w := _window(SaveSelect.Mode.SAVE)
	var got := [false]
	w.cancelled.connect(func(): got[0] = true)
	w.cursor = w.row_count() - 1
	w.confirm_current()
	assert_true(got[0], "选「返回」应发 cancelled")

func test_cancel_key_also_returns() -> void:
	var w := _window(SaveSelect.Mode.SAVE)
	var got := [false]
	w.cancelled.connect(func(): got[0] = true)
	w.on_cancel()
	assert_true(got[0], "Esc 等同于返回")

func test_default_source_is_the_autoload() -> void:
	var w := track(SaveSelect.new()) as SaveSelect
	assert_false(w.summary_source.is_valid(), "默认不注入，走 Progress 全局")
