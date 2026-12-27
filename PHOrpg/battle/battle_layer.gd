class_name BattleLayer
extends CanvasLayer
## 独立战斗层（D2）：探索场景**冻结在背景**，战斗覆盖在这之上。
##
## 这里只有「怎么打」，没有「打谁」—— 打谁完全由 NPCDefinition 决定。
##
## 弹幕按 NPCDefinition.patterns 建：**每套样式独占一个 GlyphField**，
## 因为运动栈是按场配置的，多套共用一个场会互相覆盖（见 §2.3）。
## patterns 为空时退回用场景里那个 Emitter 节点（老做法）。
##
## 菜单弹出时：弹幕、玩家、发射器全部 set_process(false)（真暂停），背景同时压暗。

signal battle_started(definition: NPCDefinition)
signal battle_finished(reason: int)

const ARENA := Rect2(190.0, 140.0, 900.0, 460.0)
const WALL := 60.0
const FRAGMENT_SPOTS := [
	Vector2(0.16, 0.20), Vector2(0.84, 0.20),
	Vector2(0.16, 0.62), Vector2(0.84, 0.62),
]
const AVATAR_SPAWN := Vector2(0.5, 0.86)
const DIM_BATTLE := 0.82
const DIM_MENU := 0.90
const DIM_TINT := Color(0.022, 0.024, 0.062, 1.0)
## 菜单选完行动后，恢复弹幕前的缓冲预告时长（秒）：让玩家看清受击/台词与场上弹幕再开动
const RESUME_GRACE := 0.85

@export var arena_view: ArenaView
## 场景里预置的弹幕场与发射器 —— 单样式（老做法）或 patterns[0] 复用它们
@export var field: GlyphField
@export var emitter: BulletEmitter
@export var avatar: BattleAvatar
@export var menu: WindowsMenu
@export var line_label: Label
@export var dim: ColorRect
@export var health_panel: HealthPanel
## i 的残影画在这里（BattleLayer 是 CanvasLayer，自己没有 _draw）
@export var afterimage_view: AfterimageView
@export var npc_visual: NpcVisual
@export var world_layers: Array[Node] = []

var session: BattleSession = null
var active: bool = false

## 本场战斗实际在跑的场与发射器（按 patterns 建，或退回场景里那一个）
var _fields: Array = []
var _emitters: Array = []
var _walls: ColliderSet = null

## 掉落掷骰。默认用 randf()；测试可以注入固定结果。
var drop_roller: Callable = Callable()

# ---- 装备持续效果的运行时状态（都是这一场的东西）----
## 装备从哪里读。默认全局 Progress；测试可以注入。
var inventory_source: Object = null

var _afterimages: Array = []
var _afterimage_timer: float = 0.0
var _last_avatar_pos: Vector2 = Vector2.ZERO
var _last_phase_index: int = -1
var _resume_grace: float = 0.0
var _frag_timer: float = 0.0
var _frag_empty_time: float = 0.0
var _frag_seq: int = 0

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
	if afterimage_view == null:
		afterimage_view = get_node_or_null("AfterimageView") as AfterimageView
	if npc_visual == null:
		npc_visual = get_node_or_null("NpcVisual") as NpcVisual
	# 兜底自建 NpcVisual：即使场景文件未重新加载或测试里直接 new() BattleLayer，也绝不会因 npc_visual==null 导致不刷 #
	if npc_visual == null:
		npc_visual = NpcVisual.new()
		npc_visual.name = "NpcVisual"
		npc_visual.visible = false
		add_child(npc_visual)
		if arena_view != null and arena_view.get_parent() == self:
			move_child(npc_visual, arena_view.get_index() + 1)
	if line_label == null:
		line_label = get_node_or_null("Line") as Label
	if dim == null:
		dim = get_node_or_null("Dim") as ColorRect
	if health_panel == null:
		health_panel = get_node_or_null("Health") as HealthPanel
	# 强制明确层级：Arena(0) < NpcVisual(2) < Bullets(5) < Avatar(10) < HUD(40) < Menu(50)
	if arena_view != null:
		arena_view.z_index = 0
	if npc_visual != null:
		npc_visual.z_index = 2
	if field != null:
		field.z_index = 5
	if menu != null:
		menu.z_index = 50
	if health_panel != null:
		health_panel.z_index = 40
	if line_label != null:
		line_label.z_index = 40
	if avatar != null:
		avatar.z_index = 10
	if world_layers.is_empty():
		var host := get_parent()
		if host != null:
			for n in ["MapLayer", "EntityLayer"]:
				var node := host.get_node_or_null(n)
				if node != null:
					world_layers.append(node)

func is_active() -> bool:
	return active

func particle_count() -> int:
	var n := 0
	for f in _fields:
		if is_instance_valid(f):
			n += f.particle_count()
	return n

# ---------------------------------------------------------------- 开打

func start_battle(definition: NPCDefinition, fragment_positions: Array = []) -> bool:
	if active or definition == null:
		return false
	_resolve_refs()

	var has_custom_spots := not fragment_positions.is_empty()
	var spots := fragment_positions if has_custom_spots else []

	session = BattleSession.new(definition, spots)
	# 标准战斗由 NpcVisual 按各 BOSS 弹幕与阶段动态发射 #；若极端情况下无 npc_visual 则自动退回内置刷点
	session.managed_fragments = (npc_visual != null)
	# 完成文案结构前，所有战斗统一显示「还要 N 次寻思」台词与「第 n 次寻思正确/错误选项」
	session.structured_ponder_ui = true
	# 玩家血量的真源在 Progress —— 于是血量全局化、入档、跨战斗延续
	session.player_state = Progress
	# 必须把全局进度喂进来 —— 否则 can_understand() 看不到前置单位，
	# 「i 需要先理解 lim」这类前置永远不会解锁。
	session.inventory = Progress.inventory
	session.understood = Progress.understood.keys()
	if not session.frozen_changed.is_connected(_on_frozen_changed):
		session.frozen_changed.connect(_on_frozen_changed)
	session.start()

	# 每场战斗重置「这一场的东西」——装备效果是现算的，但这些运行时状态要清干净
	_afterimages.clear()
	_afterimage_timer = 0.0
	_resume_grace = 0.0
	_frag_timer = 0.0
	_frag_empty_time = 0.0
	_frag_seq = 0
	_last_phase_index = session.enemy.phase_index if session.enemy != null else -1
	_push_afterimages()

	_build_arena_emitters(definition)

	if avatar != null:
		avatar.global_position = ARENA.position + ARENA.size * AVATAR_SPAWN
		avatar.velocity = Vector2.ZERO
		avatar.collider_set = arena_walls()
	if arena_view != null:
		arena_view.set_session(session)
		arena_view.set_arena(ARENA)
		arena_view.set_resume_cue(0.0, Vector2.ZERO)
	if npc_visual != null:
		var av_pos := avatar.global_position if avatar != null else ARENA.position + ARENA.size * AVATAR_SPAWN
		npc_visual.enter_battle(definition.id, ARENA, av_pos)
		npc_visual.modulate = Color(1.0, 1.0, 1.0, 0.92)
		_sync_emitters_to_npc()
	if menu != null:
		menu.close()
	if health_panel != null:
		health_panel.set_session(session)
		health_panel.position = Vector2(20.0, 20.0)

	set_active_visuals(true)
	if arena_view != null:
		arena_view.set_resume_cue(0.0, Vector2.ZERO)
	_resume_grace = 0.0
	if avatar != null:
		avatar.invulnerable = false
	_set_arena_frozen(false)
	_set_dim(DIM_BATTLE)
	_set_world_frozen(true)
	GameState.push_mode(GameState.Mode.BATTLE)
	active = true
	_refresh_line()
	battle_started.emit(definition)
	return true

# ---------------------------------------------------------------- 弹幕装配

func _build_arena_emitters(definition: NPCDefinition) -> void:
	_clear_arena_emitters()
	var pats: Array = definition.patterns
	if pats.is_empty():
		# 老做法：用场景里那一个
		if emitter != null and field != null:
			field.reset()
			field.global_position = Vector2.ZERO
			field.font = NpcVisual._font()
			emitter.field = field
			emitter.phase_index = 0
			emitter.reset_emitter()
			emitter.active = true
			emitter.set_process(true)
			emitter.configure_field()
			_emitters.append(emitter)
			_fields.append(field)
		return

	# 场景里那个发射器由 patterns 接管，必须停掉，否则它还会按自己的 pattern 发射
	if emitter != null:
		emitter.active = false

	var init_phase := session.enemy.phase_index if session != null and session.enemy != null else 0
	for i in range(pats.size()):
		var pat: BulletPattern = pats[i]
		if pat == null:
			continue
		var f: GlyphField
		if i == 0 and field != null:
			f = field
		else:
			f = GlyphField.new()
			f.name = "Bullets%d" % i
			add_child(f)
			# 插在主 Bullets 字段之后、Menu/UI 之前，彻底杜绝弹幕遮挡菜单
			if field != null and field.get_parent() == self:
				move_child(f, field.get_index() + 1)
		f.z_index = 5
		f.reset()
		f.global_position = Vector2.ZERO
		f.font = NpcVisual._font()

		var e := BulletEmitter.new()
		e.name = "Emitter%d" % i
		e.pattern = pat
		e.field = f
		e.phase_index = init_phase
		e.position = ARENA.get_center() + pat.origin_offset
		add_child(e)
		e.reset_emitter()
		e.active = true
		e.configure_field()
		_emitters.append(e)
		_fields.append(f)

func _clear_arena_emitters() -> void:
	for e in _emitters:
		if e == emitter:
			e.active = false
			continue
		if is_instance_valid(e):
			# 先 remove_child 再 queue_free —— 否则当帧 get_children 里还在（坑 37）
			remove_child(e)
			e.queue_free()
	for f in _fields:
		if f == field:
			if is_instance_valid(f):
				f.reset()
			continue
		if is_instance_valid(f):
			remove_child(f)
			f.queue_free()
	_emitters.clear()
	_fields.clear()

# ---------------------------------------------------------------- 竞技场四壁

## 四壁是常量，**只建一次**并缓存。
## 反复重建正是「第二次战斗崩溃」的根源（旧墙还在排队删除就被收进碰撞集）。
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
	if frozen:
		_resume_grace = 0.0
		if arena_view != null:
			arena_view.set_resume_cue(0.0, Vector2.ZERO)
		_set_arena_frozen(true)
		_set_dim(DIM_MENU)
	else:
		# 菜单关闭 -> 先解除压暗让玩家看清全场，若处于恢复缓冲期则等倒计时结束再解冻弹幕
		_set_dim(DIM_BATTLE)
		if _resume_grace <= 0.0:
			_set_arena_frozen(false)

func _set_arena_frozen(frozen: bool) -> void:
	if arena_view != null:
		arena_view.set_process(not frozen)
	if avatar != null:
		avatar.set_process(not frozen)
	if npc_visual != null:
		npc_visual.set_process(not frozen)
	for f in _fields:
		if is_instance_valid(f):
			f.set_process(not frozen)
	for e in _emitters:
		if is_instance_valid(e):
			e.set_process(not frozen)

func _set_dim(a: float) -> void:
	if dim != null:
		dim.color = Color(DIM_TINT.r, DIM_TINT.g, DIM_TINT.b, a)

# ---------------------------------------------------------------- 主循环

func _process(delta: float) -> void:
	if not active or session == null:
		return
	session.tick(delta)

	if session.frozen:
		return

	# 菜单选完行动后的缓冲预告期：画面已亮回战场、NPC 受击/寻思反馈照播，弹幕与移动等聚焦环缩完再恢复
	if _resume_grace > 0.0:
		_resume_grace = maxf(_resume_grace - delta, 0.0)
		if npc_visual != null and npc_visual.visible:
			npc_visual.tick_feedback(delta)
		if arena_view != null:
			var avp := avatar.global_position if avatar != null else ARENA.get_center()
			arena_view.set_resume_cue(_resume_grace / RESUME_GRACE, avp)
		if _resume_grace <= 0.0:
			_set_arena_frozen(false)
		return

	_sync_equipment(delta)

	var av_pos := avatar.global_position if avatar != null else ARENA.position + ARENA.size * AVATAR_SPAWN
	if npc_visual != null and npc_visual.visible:
		var pidx := session.enemy.phase_index if session.enemy != null else 0
		npc_visual.step_battle(delta, ARENA, av_pos, pidx)
		_sync_emitters_to_npc()

	if avatar != null:
		avatar.invulnerable = session.is_invulnerable()
		for f in _fields:
			if is_instance_valid(f):
				session.hit_test(avatar.global_position, avatar.half_extent, f.particles())
		# NPC 本体/分裂核接触判定（lim 永远差一点碰到，hazard_points 为空）
		if npc_visual != null and npc_visual.visible and not session.is_invulnerable():
			for hz in npc_visual.hazard_points():
				var hp_pos: Vector2 = hz["pos"]
				var hp_r: float = float(hz["radius"])
				if avatar.global_position.distance_to(hp_pos) <= hp_r + maxf(avatar.half_extent.x, avatar.half_extent.y):
					session.apply_damage(1.0 * session.damage_scale)
					break

	if session.is_over():
		finish()
		return

	# 阶段推进：所有发射器跟着当前阶段走（每套样式自带的 phase_index 决定它在哪一段生效）
	if session.enemy != null:
		for e in _emitters:
			if is_instance_valid(e) and e.phase_index != session.enemy.phase_index:
				e.phase_index = session.enemy.phase_index
		# ∮：击败一个「形态」（阶段推进）时清掉周围的弹幕。
		# 用阶段变化当判据，是因为多阶段 BOSS 的每一次推进就是一次「击败」。
		if session.enemy.phase_index != _last_phase_index:
			if _last_phase_index >= 0:
				_clear_bullets_near(ARENA.get_center(), _equipped_radius(ItemDefinition.Effect.CONTOUR_CLEAR))
			_last_phase_index = session.enemy.phase_index
			if npc_visual != null:
				npc_visual.phase_index = _last_phase_index
			# 切阶段时加快下一枚新阶段特色 # 的释放
			_frag_timer = maxf(_frag_timer, 2.0)

	# 碎片先由 BOSS 按当前阶段发射并推进、再判定拾取
	_tick_boss_fragments(delta, av_pos)
	session.advance_fragments(delta, ARENA, av_pos)
	if avatar != null and session.try_pick(avatar.global_position):
		open_menu()

	_refresh_line()

# ---------------------------------------------------------------- 装备的持续效果
#
# 每个效果都**每帧从「已装备」现算**，不做缓存 —— 换装备立刻生效，
# 也不会多出「缓存和背包不一致」的第二份真相。

## 当前生效的背包。注入优先 —— 效果代码全是纯计算，靠这个才能在编辑器里测。
func _inv() -> Object:
	return inventory_source if inventory_source != null else Progress.inventory

func _equipped_amount(effect: int) -> float:
	var total := 0.0
	for id in _inv().equipped:
		var d := ItemLibrary.get_item(String(id))
		if d != null and int(d.effect) == effect:
			total += float(d.amount)
	return total

func _equipped_radius(effect: int) -> float:
	for id in _inv().equipped:
		var d := ItemLibrary.get_item(String(id))
		if d != null and int(d.effect) == effect:
			return float(d.radius)
	return 0.0

func _equipped_duration(effect: int) -> float:
	for id in _inv().equipped:
		var d := ItemLibrary.get_item(String(id))
		if d != null and int(d.effect) == effect:
			return float(d.duration)
	return 0.0

func _equipped_threshold(effect: int) -> float:
	for id in _inv().equipped:
		var d := ItemLibrary.get_item(String(id))
		if d != null and int(d.effect) == effect:
			return float(d.threshold)
	return 0.0

func _player_hp_ratio() -> float:
	if session == null:
		return 1.0
	return clampf(session.player_hp / maxf(session.player_max_hp, 0.001), 0.0, 1.0)

func _sync_equipment(delta: float) -> void:
	# --- 减伤：矩阵方块常驻，ε-δ 对低血量再叠一层 ---
	var scale := 1.0 - _equipped_amount(ItemDefinition.Effect.MATRIX_REDUCE)
	if _player_hp_ratio() <= _equipped_threshold(ItemDefinition.Effect.EPSDELTA_REDUCE):
		scale *= 1.0 - _equipped_amount(ItemDefinition.Effect.EPSDELTA_REDUCE)
	session.damage_scale = clampf(scale, 0.0, 1.0)

	# --- ▽：贴危险加速。离最近的弹幕越近越快 ---
	var haste := 0.0
	var grad_a := _equipped_amount(ItemDefinition.Effect.GRAD_HASTE)
	var grad_r := _equipped_radius(ItemDefinition.Effect.GRAD_HASTE)
	if grad_a > 0.0 and grad_r > 0.0 and avatar != null:
		# **平方衰减**：判定半径要小、跌落到 0 要快，否则会退化成「全程加速」
		var t := clampf(1.0 - _nearest_bullet_distance(avatar.global_position) / grad_r, 0.0, 1.0)
		haste = grad_a * t * t
	Progress.effects.proximity_haste = haste
	if avatar != null:
		avatar.speed_scale = Progress.effects.speed_multiplier()

	# --- lim：玩家附近的弹幕减速 ---
	var slow_a := _equipped_amount(ItemDefinition.Effect.LIM_SLOW)
	var slow_r := _equipped_radius(ItemDefinition.Effect.LIM_SLOW)
	if slow_a > 0.0 and slow_r > 0.0 and avatar != null:
		_slow_bullets_near(avatar.global_position, slow_r, clampf(1.0 - slow_a, 0.05, 1.0), delta)

	# --- i：移动时留残影，残影吸弹幕 ---
	_tick_afterimages(delta)

## 离 from 最近的弹幕有多远。没有弹幕时返回 INF（于是加速为 0）。
func _nearest_bullet_distance(from: Vector2) -> float:
	var best := INF
	for f in _fields:
		if not is_instance_valid(f):
			continue
		for p in f.particles():
			if p.is_bullet and p.alive and p.is_born():
				best = minf(best, from.distance_to(p.pos))
	return best

## 让附近的弹幕「这段时间里少走一点」—— 也就是减速。
##
## 做法是沿它自己的速度**往回挪**，而不是去改速度：运动栈每帧都会重算 vel，
## 直接改会被覆盖；往回挪则对任何运动都成立（直线 / 螺旋 / 拖拽都一样）。
func _slow_bullets_near(center: Vector2, radius: float, keep: float, delta: float) -> int:
	var n := 0
	for f in _fields:
		if not is_instance_valid(f):
			continue
		for p in f.particles():
			if not p.is_bullet or not p.alive or not p.is_born():
				continue
			if center.distance_to(p.pos) > radius:
				continue
			p.pos -= p.vel * delta * (1.0 - keep)
			n += 1
	return n

func _clear_bullets_near(center: Vector2, radius: float) -> int:
	if radius <= 0.0:
		return 0
	var n := 0
	for f in _fields:
		if not is_instance_valid(f):
			continue
		for p in f.particles():
			if p.is_bullet and p.alive and p.is_born() and center.distance_to(p.pos) <= radius:
				p.alive = false
				n += 1
	return n

func _tick_afterimages(delta: float) -> void:
	var interval := _equipped_amount(ItemDefinition.Effect.I_AFTERIMAGE)
	if interval <= 0.0 or avatar == null:
		if not _afterimages.is_empty():
			_afterimages.clear()
			_push_afterimages()
		if avatar != null:
			_last_avatar_pos = avatar.global_position
		return
	var life := maxf(_equipped_duration(ItemDefinition.Effect.I_AFTERIMAGE), 0.05)
	var radius := _equipped_radius(ItemDefinition.Effect.I_AFTERIMAGE)
	# 只有**真的在动**才留影（站着不动留一串残影很怪）
	var moved := avatar.global_position.distance_to(_last_avatar_pos) > 1.0
	_last_avatar_pos = avatar.global_position
	_afterimage_timer -= delta
	if moved and _afterimage_timer <= 0.0:
		_afterimage_timer = maxf(interval, 0.05)
		_afterimages.append({"pos": avatar.global_position, "life": life, "max_life": life})
	for i in range(_afterimages.size() - 1, -1, -1):
		var a: Dictionary = _afterimages[i]
		a["life"] = float(a["life"]) - delta
		if float(a["life"]) <= 0.0:
			_afterimages.remove_at(i)
			continue
		if radius > 0.0:
			_clear_bullets_near(a["pos"], radius)
	while _afterimages.size() > 12:
		_afterimages.pop_front()
	_push_afterimages()

func _push_afterimages() -> void:
	if afterimage_view != null:
		afterimage_view.set_images(_afterimages)

## 给控制台 / 测试看：现在场上留了几个残影。
func afterimage_count() -> int:
	return _afterimages.size()

func open_menu() -> void:
	if menu == null or session == null:
		return
	menu.open(session)

## 把每个弹幕发射器动态锚定到活体 NPC 的对应部位与实时瞄准方向。
func _sync_emitters_to_npc() -> void:
	if npc_visual == null or not npc_visual.visible:
		return
	var center := ARENA.get_center()
	for i in range(_emitters.size()):
		var e: BulletEmitter = _emitters[i]
		if not is_instance_valid(e) or e.pattern == null:
			continue
		var fallback := center + e.pattern.origin_offset
		e.position = npc_visual.emitter_anchor(i, fallback)
		e.direction_override = npc_visual.emitter_aim_direction(i)

## 按当前 NPC 本体与阶段节拍发射行动碎片 (#)，并带防断粮保底。
func _tick_boss_fragments(delta: float, av_pos: Vector2) -> void:
	if session == null or not session.managed_fragments or npc_visual == null:
		return
	var pidx := session.enemy.phase_index if session.enemy != null else 0
	var spec: Dictionary = npc_visual.fragment_spec(pidx)
	var max_active: int = int(spec.get("max_active", 2))
	var interval: float = float(spec.get("interval", 2.6))
	var first_delay: float = float(spec.get("first_delay", 1.0))
	var cur := session.remaining_fragments()
	if cur == 0:
		_frag_empty_time += delta
	else:
		_frag_empty_time = 0.0
	if cur >= max_active:
		return
	_frag_timer += delta
	var need := first_delay if _frag_seq == 0 else interval
	# 防断粮保底：空场超过 1.8 秒强制加速补发，绝不让玩家干等
	var starve_ready := (cur == 0 and _frag_seq > 0 and _frag_empty_time >= 1.8)
	if _frag_timer >= need or starve_ready:
		_frag_timer = 0.0
		_frag_empty_time = 0.0
		var frag := npc_visual.spawn_fragment(_frag_seq, ARENA, av_pos, pidx, _frag_seq)
		session.add_fragment(frag)
		_frag_seq += 1

func _on_action_resolved(action: int, payload: Dictionary) -> void:
	if not active or session == null:
		return
	# 在 session.perform() 触发 frozen_changed(false) 之前先挂上恢复缓冲期，
	# 这样弹幕不会在选完选项的同一帧突然贴脸恢复。
	_resume_grace = RESUME_GRACE
	var out := session.perform(action, payload)
	if npc_visual != null:
		if action == BattleSession.Action.ATTACK:
			npc_visual.trigger_hit()
		elif action == BattleSession.Action.PONDER:
			npc_visual.trigger_ponder()
	if menu != null:
		menu.close()
	_refresh_line()
	if bool(out.get("ended", false)):
		_resume_grace = 0.0
		finish()
		return
	_set_arena_frozen(true)
	if arena_view != null:
		var avp := avatar.global_position if avatar != null else ARENA.get_center()
		arena_view.set_resume_cue(1.0, avp)

func _refresh_line() -> void:
	if line_label != null and session != null:
		line_label.text = session.enemy_line()

# ---------------------------------------------------------------- 结束与结算

func finish() -> void:
	if not active:
		return
	active = false
	var reason := session.end_reason if session != null else -1
	if menu != null:
		menu.close()
	if health_panel != null:
		health_panel.set_session(null)
	if npc_visual != null:
		npc_visual.battle_mode = false
		npc_visual.visible = false
	_apply_battle_result(reason)
	_clear_arena_emitters()
	if field != null:
		field.reset()
	if arena_view != null:
		arena_view.set_resume_cue(0.0, Vector2.ZERO)
	_resume_grace = 0.0
	if avatar != null:
		avatar.invulnerable = false
	_set_arena_frozen(false)
	_set_dim(0.0)
	set_active_visuals(false)
	_set_world_frozen(false)
	# 装备的持续效果也要收尾 —— ▽ 的贴危险加速不该被带回探索里
	Progress.effects.proximity_haste = 0.0
	_afterimages.clear()
	_push_afterimages()
	if GameState.has_mode(GameState.Mode.BATTLE):
		GameState.pop_mode_of(GameState.Mode.BATTLE)
	battle_finished.emit(reason)

## 掷一次掉落。概率 >= 1 必掉、<= 0 必不掉，中间才真的随机 —— 这样「暂定 1.0」是无损的。
func _rolls_drop(chance: float) -> bool:
	if chance >= 1.0:
		return true
	if chance <= 0.0:
		return false
	if drop_roller.is_valid():
		return bool(drop_roller.call(chance))
	return randf() < chance

## 把战斗结果落进全局进度。**通用** —— 不认任何具体单位，只看定义里的数据。
func _apply_battle_result(reason: int) -> void:
	if session == null:
		return
	var d := session.definition()
	if d == null or d.id == "":
		return
	var won := reason == BattleSession.Reason.ENEMY_DEFEATED or reason == BattleSession.Reason.UNDERSTOOD
	if not won:
		return
	# 击败**或**理解都解锁这个单位的函数（设计：函数不走掉落，见 PHO/物品/0.md）
	var fn_id: String = d.unlocked_item_id()
	if fn_id != "":
		Progress.inventory.add(fn_id)
	# 掉落物才是碎片 / 货币，按各自的概率 —— 函数不在这里
	for item_id in d.drop_table:
		if _rolls_drop(d.drop_chance):
			Progress.inventory.add(String(item_id))
	# 两种结局**分开记** —— 后续分叉要区分「理解过的」和「暴算掉的」
	match reason:
		BattleSession.Reason.UNDERSTOOD:
			Progress.mark_understood(d.id)
			Progress.bump("understood_count")
		BattleSession.Reason.ENEMY_DEFEATED:
			Progress.mark_defeated(d.id)
			Progress.bump("defeated_count")
			if d.understood_on_defeat:
				Progress.mark_understood(d.id)

## 调试控制台之类的东西盖上来时，把整场战斗停住 —— **不改变战斗状态**，
## 所以解除时要恢复成「战斗自己认为的样子」（菜单开着就该继续定格）。
func set_tool_pause(paused: bool) -> void:
	set_process(not paused)
	if menu != null:
		menu.set_process(not paused)
	if paused:
		_set_arena_frozen(true)
	else:
		_set_arena_frozen(session != null and session.frozen)

func _set_world_frozen(frozen: bool) -> void:
	for n in world_layers:
		if n == null:
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT
