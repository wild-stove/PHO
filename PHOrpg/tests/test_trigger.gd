@tool
extends McpTestSuite
## 战斗触发器：「打过了」要从 Progress 推导，不能只靠内存标记。
##
## 地图每次加载（走传送门 / 读档）都是全新实例 —— 内存里的 enabled 一律归零，
## 所以「已解决的单位不再触发」这个判断必须落在全局进度上。

func suite_name() -> String:
	return "trigger"

func _def(id: String) -> NPCDefinition:
	var d := NPCDefinition.new()
	d.id = id
	return d

func _trigger(id: String, resolved: Array) -> BattleTrigger:
	var t := track(BattleTrigger.new()) as BattleTrigger
	t.definition = _def(id)
	t.resolved_source = func(who): return resolved.has(who)
	t.enabled = true
	return t

func test_resolved_unit_disables_the_trigger() -> void:
	var t := _trigger("lim", ["lim"])
	assert_true(t.is_resolved())
	t.sync_from_progress()
	assert_false(t.enabled, "已解决的单位不该再触发")

func test_unresolved_unit_keeps_the_trigger_alive() -> void:
	var t := _trigger("lim", [])
	assert_false(t.is_resolved())
	t.sync_from_progress()
	assert_true(t.enabled, "没解决过的照常触发")

func test_understanding_and_defeat_both_count() -> void:
	# 两种结局都算「解决过」—— 触发器只管打完没有，分叉的区分留给 resolution_of
	var understood := _trigger("lim", ["lim"])
	var defeated := _trigger("int_face", ["int_face"])
	understood.sync_from_progress()
	defeated.sync_from_progress()
	assert_false(understood.enabled)
	assert_false(defeated.enabled)

func test_only_the_matching_id_disables() -> void:
	var t := _trigger("i", ["lim"])
	t.sync_from_progress()
	assert_true(t.enabled, "别人被解决了不该影响我")

func test_missing_id_never_counts_as_resolved() -> void:
	var t := track(BattleTrigger.new()) as BattleTrigger
	t.definition = NPCDefinition.new()      # id 为空
	t.resolved_source = func(_who): return true
	assert_false(t.is_resolved(), "没有 id 的单位不能被当成已解决")
	t.sync_from_progress()
	assert_true(t.enabled)

func test_no_definition_is_safe() -> void:
	var t := track(BattleTrigger.new()) as BattleTrigger
	t.resolved_source = func(_who): return true
	assert_false(t.is_resolved())
	t.sync_from_progress()
	assert_true(t.enabled, "没挂定义时保持原样，不炸")

func test_skip_flag_can_be_turned_off() -> void:
	var t := _trigger("lim", ["lim"])
	t.skip_if_resolved = false
	t.sync_from_progress()
	assert_true(t.enabled, "关掉 skip_if_resolved 后可以反复打（比如随机小怪）")
