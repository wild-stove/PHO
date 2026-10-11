@tool
extends McpTestSuite
## M2b 测试：触发区语义、地图落点、状态存档、地图注册表。
## 触发区刻意做成可 poll(candidates) 手动驱动，所以不需要加入场景树就能测。

class FlagState extends MapStateful:
	var picked: bool = false
	func save_state() -> Dictionary:
		return {"picked": picked}
	func load_state(d: Dictionary) -> void:
		picked = bool(d.get("picked", false))

func suite_name() -> String:
	return "overworld"

# ---------------------------------------------------------------- 帮手

func _agent(x: float, y: float) -> Node2D:
	var n := track(Node2D.new()) as Node2D
	n.position = Vector2(x, y)
	return n

func _area(pos: Vector2, size: Vector2) -> TriggerArea:
	var t := track(TriggerArea.new()) as TriggerArea
	t.position = pos
	t.size = size
	t.shape = TriggerShapes.RectShape.new()
	return t

func _map_with_flag(picked: bool) -> MapRoot:
	var root := track(MapRoot.new()) as MapRoot
	root.map_id = "m1"
	var f := FlagState.new()
	f.name = "Fruit"
	f.picked = picked
	root.add_child(f)
	return root

# ---------------------------------------------------------------- 形状

func test_rect_shape() -> void:
	var s := TriggerShapes.RectShape.new()
	assert_true(s.test(Vector2(1, 1), Vector2(10, 10)))
	assert_true(s.test(Vector2(5, 5), Vector2(10, 10)))
	assert_false(s.test(Vector2(6, 0), Vector2(10, 10)))

func test_circle_shape() -> void:
	var s := TriggerShapes.CircleShape.new()
	assert_true(s.test(Vector2(3, 0), Vector2(10, 10)))
	assert_false(s.test(Vector2(4, 4), Vector2(10, 10)))

# ---------------------------------------------------------------- 触发语义

func test_edge_fires_once_per_entry() -> void:
	var area := _area(Vector2.ZERO, Vector2(40, 40))
	var a := _agent(0, 0)
	var hits: Array = []
	area.triggered.connect(func(x): hits.append(x))
	area.poll([a])
	assert_eq(hits.size(), 1, "进入应触发一次")
	area.poll([a])
	assert_eq(hits.size(), 1, "边沿语义：停留不重复")

func test_level_mode_fires_every_poll() -> void:
	var area := _area(Vector2.ZERO, Vector2(40, 40))
	area.mode = TriggerArea.TriggerMode.LEVEL
	var a := _agent(0, 0)
	var hits: Array = []
	area.triggered.connect(func(x): hits.append(x))
	area.poll([a])
	area.poll([a])
	assert_eq(hits.size(), 2)

func test_exit_and_reenter_fires_again() -> void:
	var area := _area(Vector2.ZERO, Vector2(40, 40))
	var a := _agent(0, 0)
	var trig: Array = []
	var ex: Array = []
	area.triggered.connect(func(x): trig.append(x))
	area.exited.connect(func(x): ex.append(x))
	area.poll([a])
	a.position = Vector2(500, 0)
	area.poll([a])
	assert_eq(ex.size(), 1, "离开应发 exited")
	area.poll([a])
	assert_eq(ex.size(), 1, "仍在外面不重复")
	a.position = Vector2.ZERO
	area.poll([a])
	assert_eq(trig.size(), 2, "再进来立刻再触发 —— 没有冷却、不是防抖")

func test_disabled_area_stays_silent() -> void:
	var area := _area(Vector2.ZERO, Vector2(40, 40))
	area.enabled = false
	var a := _agent(0, 0)
	var hits: Array = []
	area.triggered.connect(func(x): hits.append(x))
	area.poll([a])
	assert_eq(hits.size(), 0)

func test_require_callable_gates_without_notice() -> void:
	var area := _area(Vector2.ZERO, Vector2(40, 40))
	var a := _agent(0, 0)
	var hits: Array = []
	area.triggered.connect(func(x): hits.append(x))
	area.require_callable = func(_area_self): return false
	area.poll([a])
	assert_eq(hits.size(), 0, "条件不满足应完全不响应")
	area.require_callable = func(_area_self): return true
	area.poll([a])
	assert_eq(hits.size(), 1)

func test_growing_area_counts_as_entry() -> void:
	var area := _area(Vector2.ZERO, Vector2(10, 10))
	var a := _agent(100, 0)
	var hits: Array = []
	area.triggered.connect(func(x): hits.append(x))
	area.poll([a])
	assert_eq(hits.size(), 0, "太远，不触发")
	area.size = Vector2(400, 400)
	area.poll([a])
	assert_eq(hits.size(), 1, "长大到包住已在里面的人 = 一次进入")
	area.poll([a])
	assert_eq(hits.size(), 1)

func test_moving_area_counts_as_entry() -> void:
	var area := _area(Vector2(-500, 0), Vector2(40, 40))
	var a := _agent(0, 0)
	var hits: Array = []
	area.triggered.connect(func(x): hits.append(x))
	area.poll([a])
	assert_eq(hits.size(), 0)
	area.position = Vector2.ZERO
	area.poll([a])
	assert_eq(hits.size(), 1, "把区域移到 agent 身上 = 一次进入")

# ---------------------------------------------------------------- 地图

func test_map_root_spawn_lookup() -> void:
	var root := track(MapRoot.new()) as MapRoot
	var s := Marker2D.new()
	s.name = "start"
	s.position = Vector2(10, 20)
	var d := Marker2D.new()
	d.name = "door"
	d.position = Vector2(30, 40)
	root.add_child(s)
	root.add_child(d)
	assert_eq(root.spawn_ids().size(), 2)
	assert_true(root.spawn_point("door") != null)
	assert_true(is_equal_approx(root.spawn_point("door").position.x, 30.0))
	assert_true(root.spawn_point("nope") == null, "找不到应返回 null 而不是报错")

func test_map_state_collect_and_deliver() -> void:
	var a := _map_with_flag(true)
	var data := a.collect_state()
	assert_true(data.has("Fruit"), "state_id 留空时用相对地图根的路径")

	# 换一张全新的图（模拟重进地图），回灌状态
	var b := _map_with_flag(false)
	b.deliver_state(data)
	assert_true(b.get_node("Fruit").picked, "回灌后应为已摘")

func test_map_registry() -> void:
	var r := MapRegistry.new()
	assert_false(r.has_map("x"))
	r.register("x", "res://maps/x.tscn", "door")
	assert_true(r.has_map("x"))
	assert_eq(r.scene_path("x"), "res://maps/x.tscn")
	assert_eq(r.default_spawn("x"), "door")
	assert_eq(r.default_spawn("unknown"), "start", "未知地图给个安全默认")
