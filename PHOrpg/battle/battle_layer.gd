class_name BattleLayer
extends CanvasLayer
## 独立战斗层（D2）：探索场景**冻结在背景**，战斗覆盖在这之上。
##
## 8 关共用同一套战场 —— 这里只有「怎么打」，没有「打谁」；打谁由 NPCDefinition 决定。
##
## 菜单弹出时：**弹幕、玩家、发射器全部暂停**（不是靠判定跳过，是真的 set_process(false)），
## 同时背景压暗，让窗口成为唯一焦点。

signal battle_started(definition: NPCDefinition)
signal battle_finished(reason: int)

const ARENA := Rect2(190.0, 140.0, 900.0, 460.0)
const WALL := 60.0
## 碎片摆放比例。**刻意不放在正中央** —— 玩家出生在下方，不然一进战斗就自动吃掉一个。
const FRAGMENT_SPOTS := [
	Vector2(0.16, 0.20), Vector2(0.84, 0.20),
	Vector2(0.16, 0.62), Vector2(0.84, 0.62),
]
## 玩家在战场里的出生比例
const AVATAR_SPAWN := Vector2(0.5, 0.86)
const DIM_BATTLE := 0.32
const DIM_MENU := 0.62

@export var arena_view: ArenaView
@export var field: GlyphField
@export var avatar: BattleAvatar
@export var emitter: BulletEmitter
@export var menu: WindowsMenu
@export var line_label: Label
@export var dim: ColorRect
@export var health_panel: HealthPanel
@export var world_layers: Array[Node] = []

var session: BattleSession = null
var active: bool = false

func _ready() -> void:
	_resolve_refs()
	if menu != null and not menu.action_resolved.is_connected(_on_action_resolved):
		menu.action_resolved.connect(_on_action_resolved)
	set_active_visuals(false)
	_set_dim(0.0)

func _resolve_refs() -> void:
	if arena_view == null:
		arena_view = get_node_or_null("Arena") as ArenaView
	if field == null:
		field = get_node_or_null("Bullets") as GlyphField
	if avatar == null:
		avatar = get_node_or_null("Avatar") as BattleAvatar
	if emitter == null:
		emitter = get_node_or_null("Emitter") as BulletEmitter
	if menu == null:
		menu = get_node_or_null("Menu") as WindowsMenu
	if line_label == null:
		line_label = get_node_or_null("Line") as Label
	if dim == null:
		dim = get_node_or_null("Dim") as ColorRect
	if health_panel == null:
		health_panel = get_node_or_null("Health") as HealthPanel
	if world_layers.is_empty():
		var host := get_parent()
		if host != null:
			for n in ["MapLayer", "EntityLayer"]:
				var node := host.get_node_or_null(n)
				if node != null:
					world_layers.append(node)

func is_active() -> bool:
	return active

# ---------------------------------------------------------------- 开打

func start_battle(definition: NPCDefinition, fragment_positions: Array = []) -> bool:
	if active or definition == null:
		return false
	_resolve_refs()

	var spots := fragment_positions
	if spots.is_empty():
		for s in FRAGMENT_SPOTS:
			spots.append(ARENA.position + ARENA.size * (s as Vector2))

	session = BattleSession.new(definition, spots)
	if not session.frozen_changed.is_connected(_on_frozen_changed):
		session.frozen_changed.connect(_on_frozen_changed)
	session.start()

	if field != null:
		field.reset()
		field.global_position = Vector2.ZERO
		field.font = ThemeDB.fallback_font
	if emitter != null:
		emitter.field = field
		emitter.phase_index = 0
		emitter.reset_emitter()
		emitter.active = true
		emitter.configure_field()
	if avatar != null:
		avatar.global_position = ARENA.position + ARENA.size * AVATAR_SPAWN
		avatar.velocity = Vector2.ZERO
		avatar.collider_set = arena_walls()
	if arena_view != null:
		arena_view.set_session(session)
		arena_view.set_arena(ARENA)
	if menu != null:
		menu.close()
	if health_panel != null:
		health_panel.set_session(session)
		health_panel.position = Vector2(20.0, 20.0)
	set_active_visuals(true)
	_set_arena_frozen(false)
	_set_dim(DIM_BATTLE)
	_set_world_frozen(true)
	GameState.push_mode(GameState.Mode.BATTLE)
	active = true
	_refresh_line()
	battle_started.emit(definition)
	return true

## 竞技场四壁是常量，**只建一次**并缓存。
## 反复重建正是「第二次战斗崩溃」的根源（旧墙还在排队删除就被收进碰撞集）。
var _walls: ColliderSet = null

func arena_walls() -> ColliderSet:
	if _walls == null:
		_walls = _build_walls()
	return _walls

func _build_walls() -> ColliderSet:
	var holder := get_node_or_null("Walls")
	if holder == null:
		holder = Node2D.new()
		holder.name = "Walls"
		add_child(holder)
	# 必须先 remove_child 再 queue_free：queue_free 只是排队，
	# 孩子在当帧仍然会出现在 get_children() 里，会被 ColliderSet 收进去，
	# 而 ColliderSet 存的是**节点引用** -> 下一帧就是已释放对象。
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	var c := ARENA.get_center()
	var h := WALL * 0.5
	_add_wall(holder, Vector2(c.x, ARENA.position.y - h), Vector2(ARENA.size.x + WALL * 2.0, WALL))
	_add_wall(holder, Vector2(c.x, ARENA.end.y + h), Vector2(ARENA.size.x + WALL * 2.0, WALL))
	_add_wall(holder, Vector2(ARENA.position.x - h, c.y), Vector2(WALL, ARENA.size.y))
	_add_wall(holder, Vector2(ARENA.end.x + h, c.y), Vector2(WALL, ARENA.size.y))
	var cs := ColliderSet.new()
	cs.build_from(holder)
	return cs

func _add_wall(parent: Node, pos: Vector2, size: Vector2) -> void:
	var r := StaticRect.new()
	r.position = pos
	r.size = size
	parent.add_child(r)

func set_active_visuals(v: bool) -> void:
	visible = v

# ---------------------------------------------------------------- 定格与压暗

func _on_frozen_changed(frozen: bool) -> void:
	_set_arena_frozen(frozen)
	_set_dim(DIM_MENU if frozen else DIM_BATTLE)

## 菜单弹出时真正的暂停：三个战场子系统全部停 _process。
func _set_arena_frozen(frozen: bool) -> void:
	if avatar != null:
		avatar.set_process(not frozen)
	if field != null:
		field.set_process(not frozen)
	if emitter != null:
		emitter.set_process(not frozen)

func _set_dim(a: float) -> void:
	if dim != null:
		dim.color.a = a

# ---------------------------------------------------------------- 主循环

func _process(delta: float) -> void:
	if not active or session == null:
		return
	session.tick(delta)

	if session.frozen:
		return

	if avatar != null and field != null:
		session.hit_test(avatar.global_position, avatar.half_extent, field.particles())

	if session.is_over():
		finish()
		return

	if emitter != null and session.enemy != null and emitter.phase_index != session.enemy.phase_index:
		emitter.phase_index = session.enemy.phase_index

	if avatar != null and session.try_pick(avatar.global_position):
		open_menu()

	_refresh_line()

func open_menu() -> void:
	if menu == null or session == null:
		return
	menu.open(session)

func _on_action_resolved(action: int, payload: Dictionary) -> void:
	if not active or session == null:
		return
	var out := session.perform(action, payload)
	if menu != null:
		menu.close()
	_refresh_line()
	if bool(out.get("ended", false)):
		finish()

func _refresh_line() -> void:
	if line_label != null and session != null:
		line_label.text = session.enemy_line()

# ---------------------------------------------------------------- 结束

func finish() -> void:
	if not active:
		return
	active = false
	var reason := session.end_reason if session != null else -1
	if menu != null:
		menu.close()
	if field != null:
		field.reset()
	if emitter != null:
		emitter.active = false
	if health_panel != null:
		health_panel.set_session(null)
	_set_arena_frozen(false)
	_set_dim(0.0)
	set_active_visuals(false)
	_set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.BATTLE):
		GameState.pop_mode()
	battle_finished.emit(reason)

func _set_world_frozen(frozen: bool) -> void:
	for n in world_layers:
		if n == null:
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
