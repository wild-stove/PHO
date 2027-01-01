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
signal story_finished(story_id: String)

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
## 每次「寻思」选对后对弹幕发射间隔的放宽幅度（无上限：1.0 + 0.30 * ponder_count）
const PONDER_INTERVAL_STEP := 0.10
## 每次「寻思」选对后对 # 碎片拾取半径的放大比例
const PONDER_FRAG_RADIUS_STEP := 0.04
## 行动结算清空残留 # 后的硬底线波次冷却（秒）：杜绝亚秒级连弹菜单
const MIN_WAVE_COOLDOWN := 2.0

## 全范围难度平衡旋钮（默认中性 0 / 1.0 / 1.0，不无条件白给；需要全局调难度时再调整）
@export var fragment_count_bonus: int = 0
@export var fragment_radius_scale: float = 1.0
@export var fragment_interval_scale: float = 1.0

@export var arena_view: ArenaView
## 场景里预置的弹幕场与发射器 —— 单样式（老做法）或 patterns[0] 复用它们
@export var field: GlyphField
@export var emitter: BulletEmitter
@export var avatar: BattleAvatar
@export var menu: WindowsMenu
@export var line_label: Label
@export var dialogue_window: BattleDialogueWindow
@export var dim: ColorRect
@export var health_panel: HealthPanel
## i 的残影画在这里（BattleLayer 是 CanvasLayer，自己没有 _draw）
@export var afterimage_view: AfterimageView
@export var npc_visual: NpcVisual
@export var world_layers: Array[Node] = []

var session: BattleSession = null
var active: bool = false
var story_active: bool = false
var _story_stage: StoryStage = null
var _victory_fx: VanishingField = null
var _victory_outro_active: bool = false
var _victory_outro_elapsed: float = 0.0
var _victory_orb_pos: Vector2 = Vector2.ZERO
var _outro_gate := InputGate.new()
var _picked_any_fragment: bool = false

## 本场战斗实际在跑的场与发射器（按 patterns 建，或退回场景里那一个）
var _fields: Array = []
var _emitters: Array = []
var _walls: ColliderSet = null
## 战斗盒内平台踏板（第 1 关起蓝奇点重力战使用）
var _platforms: Array = []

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
var _frag_wave_cd: float = 0.0
var _frag_seq: int = 0
var _formations := FormationChoreographer.new()
var _formation_field: GlyphField = null
var _use_formations: bool = false
var _formation_phase: bool = true
var _turn_index: int = 0
var _extra_visuals: Array = []
var _mob_timers: Array[float] = []
var _mob_steps: Array[int] = []
var _battle_dodge_time: float = 0.0
var _battle_wall_start_ms: int = 0
var _turn_dodge_time: float = 0.0
var _turn_first_frag_at: float = -1.0
var _turn_expected_cd: float = 0.0
var _grav_shift_timer: float = 0.0
var _grav_shift_idx: int = 0
var _grav_shift_interval: float = 0.0
## 第 1 关物理装备运行时冷却与边沿状态
var _ang_shield_cd: float = 0.0
var _prev_move_dir: Vector2 = Vector2.ZERO
var _dash_cd: float = 0.0
var _dash_held: bool = false
var _was_grav_grounded: bool = false
var _graze_cd: float = 0.0

func _ready() -> void:
	add_to_group("battle_layer")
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
	if line_label != null:
		# 裸 Label 已被统一的底部 Win95 字幕窗口替代，隐藏旧节点防止悬空撞车
		line_label.visible = false
	if dialogue_window == null:
		dialogue_window = get_node_or_null("DialogueWindow") as BattleDialogueWindow
	if dialogue_window == null:
		dialogue_window = BattleDialogueWindow.new()
		dialogue_window.name = "DialogueWindow"
		add_child(dialogue_window)
	if _story_stage == null:
		_story_stage = StoryStage.new()
		_story_stage.name = "StoryStage"
		_story_stage.z_index = 6
		_story_stage.finished.connect(_on_story_stage_finished)
		add_child(_story_stage)
	if _victory_fx == null:
		_victory_fx = VanishingField.new()
		_victory_fx.name = "VictoryShatter"
		_victory_fx.z_index = 8
		add_child(_victory_fx)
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
	if dialogue_window != null:
		dialogue_window.z_index = 40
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
	return active or story_active

func particle_count() -> int:
	var n := 0
	for f in _fields:
		if is_instance_valid(f):
			n += f.particle_count()
	return n

# ---------------------------------------------------------------- 开打

func start_battle(definition: NPCDefinition, fragment_positions: Array = []) -> bool:
	if definition == null:
		return false
	return start_group_battle([definition], fragment_positions)

## 支持 1~3 名敌人同场战斗（多只小怪一起刷、分别理解/暴算，单敌人调用完全兼容）
func start_group_battle(definitions: Array, fragment_positions: Array = []) -> bool:
	var valid_defs: Array[NPCDefinition] = []
	for d in definitions:
		if d is NPCDefinition:
			valid_defs.append(d)
	if active or valid_defs.is_empty():
		return false
	_resolve_refs()
	# 防御性复位：防止上一次战斗期间开过调试控制台后异常退出，把 BattleLayer/Menu 留在 process=false 导致本场直接冻结
	set_process(true)
	if menu != null:
		menu.set_process(true)

	var primary_def: NPCDefinition = valid_defs[0]
	var use_managed := (npc_visual != null)
	# 标准战斗由 NpcVisual 按各 BOSS 弹幕与阶段动态发射 #，开局不直接塞入 BattleTrigger 的静态点位，
	# 否则第 1 回合会在 t=0 立刻出现 #，绕过首回合发射延迟；无 npc_visual 时（纯无头单测）保留静态点位。
	var spots := [] if use_managed else fragment_positions

	session = BattleSession.new(valid_defs if valid_defs.size() > 1 else primary_def, spots)
	session.managed_fragments = use_managed
	# 完成文案结构前，所有战斗统一显示「还要 N 次寻思」台词与「第 n 次寻思正确/错误选项」
	session.structured_ponder_ui = false
	session.use_dialogue_bank = true
	# 玩家血量的真源在 Progress —— 于是血量全局化、入档、跨战斗延续
	session.player_state = Progress
	Progress.effects.in_battle = true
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
	_victory_outro_active = false
	_victory_outro_elapsed = 0.0
	if _victory_fx != null:
		_victory_fx.reset()
	_frag_timer = 0.0
	_frag_empty_time = 0.0
	_frag_wave_cd = _fragment_wave_cooldown()
	_frag_seq = 0
	_battle_dodge_time = 0.0
	_battle_wall_start_ms = Time.get_ticks_msec()
	_turn_dodge_time = 0.0
	_turn_first_frag_at = -1.0
	_turn_expected_cd = _frag_wave_cd
	_last_phase_index = session.enemy.phase_index if session.enemy != null else -1
	_push_afterimages()
	clear_battle_platforms()
	set_battle_gravity(false, Vector2.DOWN)
	_setup_lv1_gravity_arena(primary_def.id, _last_phase_index)

	_build_group_visuals(valid_defs)
	_build_group_emitters(valid_defs)
	_formations.reset(primary_def.id)
	_use_formations = (valid_defs.size() == 1) and FormationChoreographer.owns_primary_bullets(primary_def.id)
	_mob_timers.clear()
	_mob_steps.clear()
	for i in range(valid_defs.size()):
		# 多只小怪错峰出招（间隔 0.55s），形成有节奏的协作弹幕而不是同帧糊脸
		_mob_timers.append(0.45 + float(i) * 0.55)
		_mob_steps.append(0)
	# ∂面 / i / lim 先出标志性散弹/螺旋，再按回合与规整墙/线/环交替；其余主战先出规整墙/线/环再按回合交替
	_formation_phase = not (primary_def.id in ["partial", "i", "lim"])
	_turn_index = 0
	_picked_any_fragment = false
	_apply_cadence_active(true)

	if avatar != null:
		avatar.global_position = ARENA.position + ARENA.size * AVATAR_SPAWN
		avatar.velocity = Vector2.ZERO
		avatar.collider_set = arena_walls()
		avatar.reset_visual_state()
		if not avatar.gravity_dir_changed.is_connected(_on_avatar_gravity_changed):
			avatar.gravity_dir_changed.connect(_on_avatar_gravity_changed)
	_ang_shield_cd = 0.0
	_prev_move_dir = Vector2.ZERO
	_dash_cd = 0.0
	_dash_held = false
	_was_grav_grounded = false
	_graze_cd = 0.0
	if arena_view != null:
		arena_view.set_session(session)
		arena_view.set_arena(ARENA)
		arena_view.set_resume_cue(0.0, Vector2.ZERO)
		arena_view.set_exit_orb(false)
		arena_view.guide_fragment_enabled = (primary_def.id == "int_face")
	_sync_emitters_to_npc()
	if menu != null:
		var is_lv1_npc := primary_def.id in [
			"forced_osc", "ang_momentum", "non_inertial", "rolling", "coupled_osc", "hemisphere",
			"accel_boss", "virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket",
			"noether", "fake_a", "lv1_friction", "lv1_constraint", "lv1_coord_q", "lv1_mom_p",
		]
		menu.set_chapter_skin("lv1" if is_lv1_npc else "lv0")
		menu.start_unselected = true
		menu.close()
	if health_panel != null:
		health_panel.set_session(session)
		health_panel.position = Vector2(ARENA.position.x, 12.0)
		health_panel.visible = true
	if dialogue_window != null:
		dialogue_window.size = Vector2(ARENA.size.x, 96.0)
		dialogue_window.position = Vector2(ARENA.position.x, ARENA.end.y + 12.0)
		dialogue_window.visible = true

	set_active_visuals(true)
	var am_start := get_node_or_null("/root/AudioManager")
	if am_start != null:
		var bgm_id := "battle_boss"
		var pid := primary_def.id
		if pid == "fusion":
			bgm_id = "battle_fusion"
		elif pid == "accel_boss":
			bgm_id = "lv1_battle_accel"
		elif pid == "noether":
			bgm_id = "lv1_battle_noether"
		elif pid == "fake_a":
			bgm_id = "lv1_hidden_explore"
		elif pid.begins_with("lv1_"):
			bgm_id = "lv1_battle_mob"
		elif pid in [
			"forced_osc", "ang_momentum", "non_inertial",
			"rolling", "coupled_osc", "hemisphere",
			"virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket"
		]:
			bgm_id = "lv1_battle_elite"
		elif int(primary_def.kind) == int(NPCDefinition.Kind.RANDOM):
			bgm_id = "battle_mob"
		am_start.call("play_bgm", bgm_id, 0.08)
	if arena_view != null:
		arena_view.set_resume_cue(0.0, Vector2.ZERO)
		arena_view.set_exit_orb(false)
	_resume_grace = 0.0
	_victory_outro_active = false
	_victory_outro_elapsed = 0.0
	if _victory_fx != null:
		_victory_fx.reset()
	if avatar != null:
		avatar.invulnerable = false
	_set_arena_frozen(false)
	_set_dim(DIM_BATTLE)
	_set_world_frozen(true)
	GameState.push_mode(GameState.Mode.BATTLE)
	active = true
	_refresh_line()
	_log_timing("START npc=%s (x%d) | T1 mode=%s | expected_#_cd=%.2fs" % [
		primary_def.id, valid_defs.size(),
		("formation" if (_use_formations and _formation_phase) else "scatter"),
		_turn_expected_cd,
	])
	battle_started.emit(primary_def)
	return true

func _clear_extra_visuals() -> void:
	for v in _extra_visuals:
		if is_instance_valid(v):
			remove_child(v)
			v.queue_free()
	_extra_visuals.clear()

func _visual_for(enemy_index: int) -> NpcVisual:
	if enemy_index == 0:
		return npc_visual
	var ex_i := enemy_index - 1
	if ex_i >= 0 and ex_i < _extra_visuals.size():
		return _extra_visuals[ex_i]
	return null

func _group_slot_pos(idx: int, total: int) -> Vector2:
	var c := ARENA.get_center()
	if total <= 1:
		return c + Vector2(0.0, -35.0)
	if total == 2:
		return c + Vector2(-185.0 if idx == 0 else 185.0, -70.0)
	var xs := [-240.0, 0.0, 240.0]
	return c + Vector2(xs[clampi(idx, 0, 2)], -78.0 if idx == 1 else -52.0)

func _build_group_visuals(defs: Array[NPCDefinition]) -> void:
	_clear_extra_visuals()
	var av_pos := avatar.global_position if avatar != null else ARENA.position + ARENA.size * AVATAR_SPAWN
	if arena_view != null:
		arena_view.guide_player_pos = av_pos
		arena_view.guide_fragment_enabled = (not _picked_any_fragment and session.primary_definition() != null and session.primary_definition().id == "int_face")
	if npc_visual != null:
		npc_visual.enter_battle(defs[0].id, ARENA, av_pos)
		npc_visual.modulate = Color(1.0, 1.0, 1.0, 0.92)
		if defs.size() > 1:
			npc_visual.position = _group_slot_pos(0, defs.size())
	for i in range(1, defs.size()):
		var v := NpcVisual.new()
		v.name = "NpcVisual%d" % i
		v.z_index = 2
		add_child(v)
		if npc_visual != null and npc_visual.get_parent() == self:
			move_child(v, npc_visual.get_index() + i)
		v.enter_battle(defs[i].id, ARENA, av_pos)
		# 错开相位与初始落点，多只小怪各自按本体巡航轨迹全场移动（不重叠也不钉死）
		v._time = float(i) * 2.15
		v.position = _group_slot_pos(i, defs.size())
		v.modulate = Color(1.0, 1.0, 1.0, 0.92)
		_extra_visuals.append(v)

# ---------------------------------------------------------------- 弹幕装配

func _build_group_emitters(defs: Array[NPCDefinition]) -> void:
	_clear_arena_emitters()
	var primary_def: NPCDefinition = defs[0]
	var use_formations := (defs.size() == 1) and FormationChoreographer.owns_primary_bullets(primary_def.id)
	var any_mob_choreo := false
	for d in defs:
		if FormationChoreographer.is_choreographed_mob(d.id):
			any_mob_choreo = true
			break
	var total_pats := 0
	for d in defs:
		total_pats += d.patterns.size()
	if total_pats == 0:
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
	if emitter != null:
		emitter.active = false

	var init_phase := session.enemy.phase_index if session != null and session.enemy != null else 0
	var global_i := 0
	for ei in range(defs.size()):
		var d: NPCDefinition = defs[ei]
		for li in range(d.patterns.size()):
			var pat: BulletPattern = d.patterns[li]
			if pat == null:
				continue
			var f: GlyphField
			if global_i == 0 and field != null:
				f = field
			else:
				f = GlyphField.new()
				f.name = "Bullets%d" % global_i
				add_child(f)
				if field != null and field.get_parent() == self:
					move_child(f, field.get_index() + 1)
			f.z_index = 5
			f.reset()
			f.global_position = Vector2.ZERO
			f.font = NpcVisual._font()

			var e := BulletEmitter.new()
			e.name = "Emitter%d" % global_i
			e.pattern = pat
			e.field = f
			e.phase_index = init_phase
			e.position = _group_slot_pos(ei, defs.size()) + pat.origin_offset
			e.set_meta("enemy_index", ei)
			e.set_meta("local_emitter_index", li)
			var mob_choreo := FormationChoreographer.is_choreographed_mob(d.id)
			e.set_meta("mob_choreo", mob_choreo)
			add_child(e)
			e.reset_emitter()
			e.active = not mob_choreo
			e.configure_field()
			_emitters.append(e)
			_fields.append(f)
			global_i += 1

	if use_formations or any_mob_choreo:
		var ff := GlyphField.new()
		ff.name = "Formations"
		add_child(ff)
		if field != null and field.get_parent() == self:
			move_child(ff, field.get_index() + 1)
		ff.z_index = 5
		ff.global_position = Vector2.ZERO
		ff.font = NpcVisual._font()
		ff.motions = [GlyphMotions.Linear.new()]
		_formation_field = ff
		_fields.append(ff)

func _build_arena_emitters(definition: NPCDefinition) -> void:
	_build_group_emitters([definition])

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
	_formation_field = null
	_use_formations = false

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
	for v in _extra_visuals:
		if is_instance_valid(v):
			v.set_process(not frozen)
	for f in _fields:
		if is_instance_valid(f):
			f.set_process(not frozen)
	for e in _emitters:
		if is_instance_valid(e):
			e.set_process(not frozen)
	for bp in _platforms:
		if is_instance_valid(bp):
			bp.set_process(not frozen)

func _set_dim(a: float) -> void:
	if dim != null:
		dim.color = Color(DIM_TINT.r, DIM_TINT.g, DIM_TINT.b, a)

# ---------------------------------------------------------------- 主循环

func _process(delta: float) -> void:
	if not active or session == null:
		return
	if _victory_outro_active:
		_victory_outro_elapsed += delta
		# 0.45s 碎裂/升华起步后，玩家随时可吃完台词按确认键或走过去吃 ✦ 离场（不强制截断阅读）
		if _victory_outro_elapsed >= 0.45:
			var ate_orb := avatar != null and avatar.global_position.distance_to(_victory_orb_pos) <= 34.0
			var pressed := _outro_gate.pressed_edge("confirm") or _outro_gate.pressed_edge("interact")
			if ate_orb or pressed:
				finish()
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
	_step_battle_platforms(delta)
	_battle_dodge_time += delta
	_turn_dodge_time += delta

	var av_pos := avatar.global_position if avatar != null else ARENA.position + ARENA.size * AVATAR_SPAWN
	if arena_view != null:
		arena_view.guide_player_pos = av_pos
		arena_view.guide_fragment_enabled = (not _picked_any_fragment and session.primary_definition() != null and session.primary_definition().id == "int_face")
	for ei in range(session.enemies.size()):
		var v := _visual_for(ei)
		var act: BattleActor = session.enemies[ei]
		if v == null or act == null:
			continue
		if act.is_resolved():
			v.visible = false
			continue
		v.visible = true
		v.step_battle(delta, ARENA, av_pos, act.phase_index)
	_sync_emitters_to_npc()
	if _formation_field != null and is_instance_valid(_formation_field):
		if _use_formations and npc_visual != null and npc_visual.visible:
			var pidx := session.enemy.phase_index if session.enemy != null else 0
			_apply_cadence_active(true)
			if _formation_phase:
				if avatar != null:
					_formations.gravity_dir = avatar.gravity_dir
				_formations.step(delta, _formation_field, ARENA, av_pos, npc_visual.position, pidx, _bullet_interval_scale())
		# 4 种随机小怪的专属错峰特色弹幕（series 长矛 / diff 切线 / remainder 缺口环 / product 交替短棍）
		var alive_mobs := session.active_enemy_indices().size()
		var group_polite := 1.0 + 0.18 * float(maxi(alive_mobs - 1, 0))
		for ei in range(session.enemies.size()):
			if ei >= _mob_timers.size():
				break
			var act_m: BattleActor = session.enemies[ei]
			if act_m == null or act_m.is_resolved() or act_m.definition == null:
				continue
			if not FormationChoreographer.is_choreographed_mob(act_m.definition.id):
				continue
			var vm := _visual_for(ei)
			if vm == null or not vm.visible:
				continue
			_mob_timers[ei] -= delta
			if _mob_timers[ei] <= 0.0:
				var cd := FormationChoreographer.fire_mob_step(act_m.definition.id, _mob_steps[ei], _formation_field, ARENA, av_pos, vm.position)
				_mob_steps[ei] += 1
				var p_scale := 1.0 + PONDER_INTERVAL_STEP * float(maxi(act_m.ponder_count, 0))
				_mob_timers[ei] = cd * p_scale * group_polite

	if avatar != null:
		_step_battle_platforms(delta)
		if _grav_shift_interval > 0.0 and avatar.gravity_mode:
			_grav_shift_timer -= delta
			if _grav_shift_timer <= 0.0:
				_grav_shift_timer = _grav_shift_interval
				var dirs := [Vector2.DOWN, Vector2.RIGHT, Vector2.UP, Vector2.LEFT]
				_grav_shift_idx = (_grav_shift_idx + 1) % dirs.size()
				var next_g: Vector2 = dirs[_grav_shift_idx]
				schedule_battle_gravity(next_g, 0.55)
				# Sans 风格：重力摔向新壁后立刻沿新底壁亮起 0.95s 预警刺带，逼玩家摔壁即跳！
				if _formation_field != null and is_instance_valid(_formation_field):
					GlyphFormations.spawn_wall_slam_spikes(_formation_field, ARENA, next_g, 0.95, 0.36, "▲▲▲", Color(0.38, 0.90, 1.0, 1.0), 2.0)
		avatar.invulnerable = session.is_invulnerable()
		for f in _fields:
			if is_instance_valid(f):
				session.hit_test(avatar.global_position, avatar.half_extent, f.particles())
		# 所有在场 NPC 本体/分裂核接触判定（lim 永远差一点碰到，hazard_points 为空）
		if not session.is_invulnerable():
			var contact_dmg := _contact_damage()
			var hit_body := false
			for ei in range(session.enemies.size()):
				var v := _visual_for(ei)
				if v == null or not v.visible:
					continue
				for hz in v.hazard_points():
					var hp_pos: Vector2 = hz["pos"]
					var hp_r: float = float(hz["radius"])
					if avatar.global_position.distance_to(hp_pos) <= hp_r + maxf(avatar.half_extent.x, avatar.half_extent.y):
						session.apply_damage(contact_dmg * session.damage_scale)
						hit_body = true
						break
				if hit_body:
					break

	if session.is_over():
		finish()
		return

	# 阶段推进 + 寻思减压：同步各发射器的阶段与无上限发射间隔放宽倍率
	if session.enemy != null:
		var iscale := _bullet_interval_scale()
		for e in _emitters:
			if is_instance_valid(e):
				if e.phase_index != session.enemy.phase_index:
					e.phase_index = session.enemy.phase_index
				e.interval_scale = iscale
		# ∮：击败一个「形态」（阶段推进）时清掉周围的弹幕。
		# 用阶段变化当判据，是因为多阶段 BOSS 的每一次推进就是一次「击败」。
		if session.enemy.phase_index != _last_phase_index:
			if _last_phase_index >= 0:
				_clear_bullets_near(ARENA.get_center(), _equipped_radius(ItemDefinition.Effect.CONTOUR_CLEAR))
			_last_phase_index = session.enemy.phase_index
			if npc_visual != null:
				npc_visual.phase_index = _last_phase_index
			if session.enemy.definition != null:
				_setup_lv1_gravity_arena(session.enemy.definition.id, _last_phase_index)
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
	# --- 减伤：矩阵方块常驻，ε-δ 低血量叠一层，拉格朗日量 L 常驻再减 15% ---
	var scale := 1.0 - _equipped_amount(ItemDefinition.Effect.MATRIX_REDUCE)
	if _player_hp_ratio() <= _equipped_threshold(ItemDefinition.Effect.EPSDELTA_REDUCE):
		scale *= 1.0 - _equipped_amount(ItemDefinition.Effect.EPSDELTA_REDUCE)
	var lag_red := _equipped_amount(ItemDefinition.Effect.LAGRANGIAN_PATH)
	if lag_red > 0.0:
		scale *= 1.0 - lag_red
	session.damage_scale = clampf(scale, 0.0, 1.0)

	# --- S'：蓝奇点重力战允许空中二段轻跳 ---
	if avatar != null:
		avatar.extra_air_jumps = 1 if _equipped_amount(ItemDefinition.Effect.NON_INERTIAL_JUMP) > 0.0 else 0

	# --- L⃗（角动量）：急转弯触发 0.35s 切向护盾（冷却 5s）---
	_ang_shield_cd = maxf(0.0, _ang_shield_cd - delta)
	var ang_dur := _equipped_amount(ItemDefinition.Effect.ANG_MOM_SHIELD)
	if ang_dur > 0.0 and avatar != null:
		var vel_len := avatar.velocity.length()
		if vel_len > 60.0:
			var cur_dir := avatar.velocity / vel_len
			if _prev_move_dir.length_squared() > 0.5 and cur_dir.dot(_prev_move_dir) < 0.25 and _ang_shield_cd <= 0.0:
				session._invuln = maxf(session._invuln, ang_dur)
				_ang_shield_cd = maxf(_equipped_duration(ItemDefinition.Effect.ANG_MOM_SHIELD), 2.0)
			_prev_move_dir = cur_dir

	# --- a⃗（加速度）：Shift 触发短距瞬时冲刺 + 0.18s 穿透无敌（冷却 3.5s）---
	_dash_cd = maxf(0.0, _dash_cd - delta)
	var dash_on := _equipped_amount(ItemDefinition.Effect.ACCEL_DASH) > 0.0
	if dash_on and avatar != null:
		var shift_now := Input.is_physical_key_pressed(KEY_SHIFT)
		var shift_edge := shift_now and not _dash_held
		_dash_held = shift_now
		if shift_edge and _dash_cd <= 0.0:
			var d_dir := Vector2(
				Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
				Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
			)
			if d_dir.length_squared() < 0.05 and avatar.velocity.length_squared() > 16.0:
				d_dir = avatar.velocity.normalized()
			elif d_dir.length_squared() < 0.05:
				d_dir = Vector2.RIGHT
			else:
				d_dir = d_dir.normalized()
			var np := avatar.global_position + d_dir * 92.0
			avatar.global_position = Vector2(
				clampf(np.x, ARENA.position.x + avatar.half_extent.x, ARENA.end.x - avatar.half_extent.x),
				clampf(np.y, ARENA.position.y + avatar.half_extent.y, ARENA.end.y - avatar.half_extent.y)
			)
			session._invuln = maxf(session._invuln, maxf(_equipped_duration(ItemDefinition.Effect.ACCEL_DASH), 0.18))
			_dash_cd = 3.5
			var am_dash := get_node_or_null("/root/AudioManager")
			if am_dash != null:
				am_dash.call("play_sfx", "lv1_dash", -6.0)

	# --- μ（纯滚切线）：松键急停稳态，静止期间受击无敌延长 +0.35s ---
	var mu_bonus := _equipped_amount(ItemDefinition.Effect.MU_BRAKE)
	if mu_bonus > 0.0 and avatar != null:
		var stationary := avatar.velocity.length() < 18.0
		session.invuln_time = 0.8 + (mu_bonus if stationary else 0.0)
	else:
		session.invuln_time = 0.8

	# --- Ω（耦合振子）：# 碎片存在时间延长 + 轻微向奇点靠拢 ---
	var coup_r := _equipped_radius(ItemDefinition.Effect.COUPLED_SYNC)
	if coup_r > 0.0 and avatar != null and session != null:
		for f_obj in session.fragments:
			if f_obj != null and not f_obj.collected:
				var to_av: Vector2 = avatar.global_position - f_obj.pos
				var dist_f := to_av.length()
				if dist_f > 6.0 and dist_f <= coup_r:
					f_obj.pos += (to_av / dist_f) * 48.0 * delta

	# --- θ_c（半球脱离）：蓝奇点重力落地瞬间清除脚下极近处贴地弹幕 ---
	var thc_r := _equipped_radius(ItemDefinition.Effect.THETA_C_BOUNCE)
	if thc_r > 0.0 and avatar != null and avatar.gravity_mode:
		if not _was_grav_grounded and avatar.gravity_grounded:
			_clear_bullets_near(avatar.global_position, thc_r)
		_was_grav_grounded = avatar.gravity_grounded

	# --- δr（虚位移）：极近擦弹（未命中）缩减下一次 # 冷却 -0.60s ---
	_graze_cd = maxf(0.0, _graze_cd - delta)
	var dr_trim := _equipped_amount(ItemDefinition.Effect.DELTA_R_GRAZE)
	var dr_rad := _equipped_radius(ItemDefinition.Effect.DELTA_R_GRAZE)
	if dr_trim > 0.0 and dr_rad > 0.0 and avatar != null and _graze_cd <= 0.0:
		var near_d := _nearest_bullet_distance(avatar.global_position)
		if near_d > 14.0 and near_d <= dr_rad + 14.0:
			_frag_wave_cd = maxf(0.0, _frag_wave_cd - dr_trim)
			_frag_timer += dr_trim
			_graze_cd = 0.90

	# --- 阻尼碎片：全场弹幕减速 ---
	var damp_mul := Progress.effects.bullet_speed_multiplier()
	if damp_mul < 0.999:
		_slow_bullets_near(ARENA.get_center(), 2000.0, damp_mul, delta)

	# --- 张力碎片：立刻在玩家身旁安全位置拉来 1 枚 # ---
	if Progress.effects.pending_pull_fragment and avatar != null and session != null:
		Progress.effects.pending_pull_fragment = false
		var pull_pos := Vector2(
			clampf(avatar.global_position.x + 76.0, ARENA.position.x + 48.0, ARENA.end.x - 48.0),
			clampf(avatar.global_position.y - 36.0, ARENA.position.y + 48.0, ARENA.end.y - 48.0)
		)
		var f_pull := ActionFragment.new(_frag_seq, pull_pos, "#")
		_frag_seq += 1
		f_pull.max_life = 9.0
		session.fragments.append(f_pull)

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

func _on_avatar_gravity_changed(_new_dir: Vector2) -> void:
	if session == null:
		return
	if _equipped_amount(ItemDefinition.Effect.NON_INERTIAL_JUMP) > 0.0:
		session._invuln = maxf(session._invuln, maxf(_equipped_duration(ItemDefinition.Effect.NON_INERTIAL_JUMP), 0.40))

func _push_bullets_away(center: Vector2, dist: float) -> int:
	if dist <= 0.0:
		return 0
	var n := 0
	for f in _fields:
		if not is_instance_valid(f):
			continue
		for p in f.particles():
			if p.is_bullet and p.alive and p.is_born():
				var away: Vector2 = p.pos - center
				var d_dir := away.normalized() if away.length_squared() > 1.0 else Vector2.UP
				p.pos += d_dir * dist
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
	var moved := avatar.global_position.distance_to(_last_avatar_pos) > 1.5
	_last_avatar_pos = avatar.global_position
	_afterimage_timer -= delta
	if moved and _afterimage_timer <= 0.0:
		_afterimage_timer = maxf(interval, 0.25)
		# arm = 0.18s 延迟生效（只保护身后留影，不在玩家贴脸处无敌消弹）；每个残影最多吸收 2 颗弹幕后消散
		_afterimages.append({
			"pos": avatar.global_position,
			"life": life,
			"max_life": life,
			"arm": 0.18,
			"absorbs": 2,
		})
	for i in range(_afterimages.size() - 1, -1, -1):
		var a: Dictionary = _afterimages[i]
		a["life"] = float(a["life"]) - delta
		a["arm"] = maxf(float(a.get("arm", 0.0)) - delta, 0.0)
		if float(a["life"]) <= 0.0:
			_afterimages.remove_at(i)
			continue
		if radius > 0.0 and float(a["arm"]) <= 0.0:
			var left := int(a.get("absorbs", 1))
			var cleared := _clear_bullets_near_limited(a["pos"], radius, left)
			if cleared > 0:
				left -= cleared
				a["absorbs"] = left
				if left <= 0:
					_afterimages.remove_at(i)
	while _afterimages.size() > 2:
		_afterimages.pop_front()
	_push_afterimages()

func _clear_bullets_near_limited(center: Vector2, radius: float, max_n: int) -> int:
	if radius <= 0.0 or max_n <= 0:
		return 0
	var n := 0
	for f in _fields:
		if not is_instance_valid(f):
			continue
		for p in f.particles():
			if p.is_bullet and p.alive and p.is_born() and center.distance_to(p.pos) <= radius:
				p.alive = false
				n += 1
				if n >= max_n:
					return n
	return n

func _push_afterimages() -> void:
	if afterimage_view != null:
		afterimage_view.set_images(_afterimages)

## 给控制台 / 测试看：现在场上留了几个残影。
func afterimage_count() -> int:
	return _afterimages.size()

func open_menu() -> void:
	if menu == null or session == null:
		return
	_picked_any_fragment = true
	if arena_view != null:
		arena_view.guide_fragment_enabled = false
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "catch_hash", -5.0)
	menu.open(session)

## 把每个弹幕发射器动态锚定到活体 NPC 的对应部位与实时瞄准方向。
func _contact_damage() -> float:
	if session == null or session.definition() == null:
		return 2.0
	match int(session.definition().kind):
		NPCDefinition.Kind.TUTORIAL:
			return 1.0
		NPCDefinition.Kind.RANDOM:
			return 2.0
		NPCDefinition.Kind.BOSS:
			return 3.0
		_:
			return 2.0

func _sync_emitters_to_npc() -> void:
	if session == null:
		return
	var center := ARENA.get_center()
	for i in range(_emitters.size()):
		var e: BulletEmitter = _emitters[i]
		if not is_instance_valid(e) or e.pattern == null:
			continue
		var ei: int = int(e.get_meta("enemy_index", 0))
		var li: int = int(e.get_meta("local_emitter_index", i))
		if bool(e.get_meta("mob_choreo", false)):
			e.active = false
			continue
		var act := session.target_actor(ei)
		if act != null and act.is_resolved():
			e.active = false
			continue
		var v := _visual_for(ei)
		if v == null or not v.visible:
			continue
		var fallback := center + e.pattern.origin_offset
		e.position = v.emitter_anchor(li, fallback)
		e.direction_override = v.emitter_aim_direction(li)

## 同步「规整宏观编队 ↔ 原散弹/螺旋阵型」的阶段开关，二者交错出现而不互相糊脸
func _apply_cadence_active(can_fire: bool) -> void:
	if not _use_formations:
		return
	var scatter_on := can_fire and (not _formation_phase)
	for e in _emitters:
		if is_instance_valid(e):
			e.active = scatter_on

## 按当前寻思次数计算无上限的弹幕发射间隔放宽倍率（1.0 + 0.30 * ponder_count）
func _bullet_interval_scale() -> float:
	var pc := session.enemy.ponder_count if session != null and session.enemy != null else 0
	return 1.0 + PONDER_INTERVAL_STEP * float(maxi(pc, 0))

## 按全范围平衡参数与当前寻思次数计算 # 碎片的拾取半径（无上限）
func _effective_fragment_radius(base_radius: float = 14.0) -> float:
	var pc := session.enemy.ponder_count if session != null and session.enemy != null else 0
	return base_radius * maxf(fragment_radius_scale, 0.5) * (1.0 + PONDER_FRAG_RADIUS_STEP * float(maxi(pc, 0)))

## 行动结算后的波次冷却（秒）：教学 2.0s / 小怪 2.4s / 小Boss与支线 4.2s / 大Boss 4.8s
## （不再随寻思缩短波次冷却，保证中后期每回合都有饱满的纯弹幕躲避时长）
func _fragment_wave_cooldown() -> float:
	var base := 2.6
	if session != null and session.definition() != null:
		match int(session.definition().kind):
			NPCDefinition.Kind.TUTORIAL:
				base = 2.0
			NPCDefinition.Kind.RANDOM:
				base = 2.4
			NPCDefinition.Kind.MINI_BOSS, NPCDefinition.Kind.BRANCH:
				base = 4.2
			NPCDefinition.Kind.BOSS:
				base = 4.8
	return maxf(base, MIN_WAVE_COOLDOWN)

## 按当前 NPC 本体与阶段节拍发射行动碎片 (#)，结合波次冷却、全范围难度平衡与寻思增益。
func _tick_boss_fragments(delta: float, av_pos: Vector2) -> void:
	if session == null or not session.managed_fragments or npc_visual == null:
		return
	# 波次冷却期：行动结算清场后，必须完整躲完这一小波弹幕再放新 #（冷却结束瞬间立刻出本波首枚）
	if _frag_wave_cd > 0.0:
		_frag_wave_cd = maxf(_frag_wave_cd - delta, 0.0)
		_frag_timer = 0.0
		_frag_empty_time = 0.0
		if _frag_wave_cd > 0.0:
			return
		var pidx_cd := session.enemy.phase_index if session.enemy != null else 0
		var frag_cd := npc_visual.spawn_fragment(_frag_seq, ARENA, av_pos, pidx_cd, _frag_seq)
		_clamp_fragment_for_gravity(frag_cd, _frag_seq)
		var coup_ext_cd := _equipped_amount(ItemDefinition.Effect.COUPLED_SYNC)
		if coup_ext_cd > 0.0:
			frag_cd.max_life *= (1.0 + coup_ext_cd)
		frag_cd.radius = _effective_fragment_radius(frag_cd.radius)
		session.add_fragment(frag_cd)
		_frag_seq += 1
		if _turn_first_frag_at < 0.0:
			_turn_first_frag_at = _turn_dodge_time
			var bid := session.primary_definition().id if session.primary_definition() != null else "?"
			_log_timing("%s T%d | # spawned at %.2fs (expected %.2fs)" % [
				bid, _turn_index + 1, _turn_first_frag_at, _turn_expected_cd
			])
		return

	var pidx := session.enemy.phase_index if session.enemy != null else 0
	var pc := session.enemy.ponder_count if session.enemy != null else 0
	var spec: Dictionary = npc_visual.fragment_spec(pidx)
	var max_active: int = maxi(int(spec.get("max_active", 2)) + fragment_count_bonus + pc, 1)
	var interval: float = float(spec.get("interval", 2.6)) * maxf(fragment_interval_scale, 0.25) / (1.0 + 0.15 * float(maxi(pc, 0)))
	var first_delay: float = float(spec.get("first_delay", 1.0)) * maxf(fragment_interval_scale, 0.25)
	var cur := session.remaining_fragments()
	if cur == 0:
		_frag_empty_time += delta
	else:
		_frag_empty_time = 0.0
	if cur >= max_active:
		return
	_frag_timer += delta
	var need := first_delay if _frag_seq == 0 else interval
	# 防断粮保底：空场超过 1.4 秒强制加速补发，绝不让玩家干等
	var starve_ready := (cur == 0 and _frag_seq > 0 and _frag_empty_time >= 1.4)
	if _frag_timer >= need or starve_ready:
		_frag_timer = 0.0
		_frag_empty_time = 0.0
		var frag := npc_visual.spawn_fragment(_frag_seq, ARENA, av_pos, pidx, _frag_seq)
		_clamp_fragment_for_gravity(frag, _frag_seq)
		var coup_ext := _equipped_amount(ItemDefinition.Effect.COUPLED_SYNC)
		if coup_ext > 0.0:
			frag.max_life *= (1.0 + coup_ext)
		frag.radius = _effective_fragment_radius(frag.radius)
		session.add_fragment(frag)
		_frag_seq += 1

func _on_action_resolved(action: int, payload: Dictionary) -> void:
	if not active or session == null:
		return
	# 在 session.perform() 触发 frozen_changed(false) 之前先挂上恢复缓冲期，
	# 这样弹幕不会在选完选项的同一帧突然贴脸恢复。
	_resume_grace = RESUME_GRACE
	var out := session.perform(action, payload)
	var tidx := int(out.get("target", 0))
	var tv := _visual_for(tidx)
	var am_act := get_node_or_null("/root/AudioManager")
	if am_act != null:
		if action == BattleSession.Action.ATTACK:
			var acc := float(out.get("accuracy", 1.0))
			if acc >= 0.85:
				am_act.call("play_sfx", "hit_great", -4.0)
			elif acc >= 0.35:
				am_act.call("play_sfx", "hit_ok", -5.0)
			else:
				am_act.call("play_sfx", "hit_miss", -5.0)
		elif action == BattleSession.Action.PONDER:
			am_act.call("play_sfx", "ponder_ok" if bool(out.get("correct", false)) else "ponder_bad", -5.0)
		elif action == BattleSession.Action.UNDERSTAND:
			am_act.call("play_sfx", "understand_win", -3.0)
	if tv != null:
		if action == BattleSession.Action.ATTACK:
			tv.trigger_hit()
		elif action == BattleSession.Action.PONDER:
			tv.trigger_ponder()
	# 多敌战时，刚被击败或理解的目标立刻碎裂/升华并停火
	for ei in range(session.enemies.size()):
		var act: BattleActor = session.enemies[ei]
		if act != null and act.is_resolved():
			var ev := _visual_for(ei)
			if ev != null and ev.visible:
				_burst_enemy_outro(ev, act.spared or (action == BattleSession.Action.UNDERSTAND))
				ev.visible = false
			for e in _emitters:
				if is_instance_valid(e) and int(e.get_meta("enemy_index", 0)) == ei:
					e.active = false
	# 寻思选对后：立刻同步无上限弹幕减压
	if action == BattleSession.Action.PONDER and bool(out.get("correct", false)):
		var iscale := _bullet_interval_scale()
		for e in _emitters:
			if is_instance_valid(e):
				e.interval_scale = iscale
	# --- ω（受迫共振）：暴算命中极窄白金核心时回血 +1 HP 并延迟弹幕恢复 +0.35s ---
	if action == BattleSession.Action.ATTACK and float(out.get("accuracy", 0.0)) >= 1.15:
		var om_heal := _equipped_amount(ItemDefinition.Effect.OMEGA_RESONANCE)
		if om_heal > 0.0:
			Progress.heal(om_heal)
			_resume_grace += maxf(_equipped_duration(ItemDefinition.Effect.OMEGA_RESONANCE), 0.35)
	# --- S（哈密顿-雅可比）：菜单恢复时全场弹幕向外退开 28px ---
	var push_s := _equipped_amount(ItemDefinition.Effect.ACTION_S_PUSH)
	if push_s > 0.0 and avatar != null:
		_push_bullets_away(avatar.global_position, push_s)
	# --- {·,·}（泊松括号）：寻思或回忆结束后缓冲 +0.25s 并清除 36px 内贴脸弹幕 ---
	if action == BattleSession.Action.PONDER or action == BattleSession.Action.RECALL:
		var pois_g := _equipped_amount(ItemDefinition.Effect.POISSON_CLEAR)
		if pois_g > 0.0 and avatar != null:
			_resume_grace += pois_g
			_clear_bullets_near(avatar.global_position, maxf(_equipped_radius(ItemDefinition.Effect.POISSON_CLEAR), 36.0))
	if menu != null:
		menu.close()
	_refresh_line()
	var bid_end := session.primary_definition().id if session.primary_definition() != null else "?"
	var act_names := ["NONE", "ATTACK", "PONDER", "RECALL", "UNDERSTAND"]
	var act_name: String = act_names[action] if (action >= 0 and action < act_names.size()) else str(action)
	_log_timing("%s T%d END | mode=%s | dodge=%.2fs (first_#=%.2fs) | action=%s | dodge_total=%.2fs" % [
		bid_end, _turn_index + 1,
		("formation" if (_use_formations and _formation_phase) else "scatter"),
		_turn_dodge_time, _turn_first_frag_at, act_name, _battle_dodge_time,
	])
	if bool(out.get("ended", false)):
		_resume_grace = 0.0
		var end_won := session.end_reason == BattleSession.Reason.ENEMY_DEFEATED or session.end_reason == BattleSession.Reason.UNDERSTOOD
		var live_scene := is_inside_tree() and get_parent() != null and get_parent().get_node_or_null("MapLayer") != null
		if end_won and live_scene and bid_end != "fusion":
			# 实机胜利收尾：立即淡出战斗音乐，清弹幕停火，保留玩家奇点自由移动；
			# 玩家看完 cmd.exe 退场台词后吃掉中央 ✦ 或按确认键即可离场
			var am_win := get_node_or_null("/root/AudioManager")
			if am_win != null:
				am_win.call("stop_bgm", 0.45)
			_victory_outro_active = true
			_victory_outro_elapsed = 0.0
			_victory_orb_pos = ARENA.get_center()
			_outro_gate.reset(["confirm", "interact"])
			# 战斗结束立刻关闭蓝奇点重力与踏板，让奇点自由飞向中央胜利光点！
			set_battle_gravity(false, Vector2.DOWN)
			clear_battle_platforms()
			session.fragments.clear()
			for f in _fields:
				if is_instance_valid(f):
					f.reset()
			_set_arena_frozen(true)
			if avatar != null:
				avatar.set_process(true)
			if arena_view != null:
				arena_view.set_process(true)
				var orb_col := Color("#4cf07a") if session.end_reason == BattleSession.Reason.UNDERSTOOD else Color("#ffcb57")
				arena_view.set_exit_orb(true, _victory_orb_pos, orb_col)
			_set_dim(DIM_BATTLE)
			if dialogue_window != null:
				if session.enemies.size() > 1:
					var entries: Array = []
					for ei in range(session.enemies.size()):
						var act: BattleActor = session.enemies[ei]
						if act == null or act.definition == null:
							continue
						var line_txt := act.outro_line()
						if line_txt == "":
							line_txt = "……"
						entries.append({
							"index": ei,
							"name": session.target_display_name(ei),
							"text": line_txt,
							"ready": act.spared,
							"active": true,
						})
					if not entries.is_empty():
						dialogue_window.set_lines(entries)
				elif session.primary_definition() != null:
					var d := session.primary_definition()
					if not d.outro_lines.is_empty():
						dialogue_window.set_line(String(d.outro_lines[0]), d.display_name)
			return
		finish()
		return
	# 方案 1（波次节奏保护）：行动结算后清空场上残留 #，进入最小波次冷却，杜绝亚秒级连弹菜单
	session.fragments.clear()
	_frag_wave_cd = _fragment_wave_cooldown()
	_frag_timer = 0.0
	_frag_empty_time = 0.0
	_turn_dodge_time = 0.0
	_turn_first_frag_at = -1.0
	_turn_expected_cd = _frag_wave_cd
	# 按回合交替切换「规整编队 ↔ 散弹/螺旋阵型」机制（取代中途按秒硬切）
	_turn_index += 1
	if _use_formations:
		var pid_keep := session.primary_definition().id if session.primary_definition() != null else ""
		var always_choreo := pid_keep in [
			"forced_osc", "ang_momentum", "non_inertial",
			"rolling", "coupled_osc", "hemisphere", "accel_boss",
			"virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket",
			"noether", "fake_a",
		]
		if always_choreo:
			_formation_phase = true
		else:
			_formation_phase = not _formation_phase
		if _formation_phase and session.primary_definition() != null:
			_formations.reset(session.primary_definition().id)
		else:
			# 切入散弹回合时重置发射器计时，确保 pattern.start_delay 正常生效
			for e in _emitters:
				if is_instance_valid(e):
					e.reset_emitter()
		_apply_cadence_active(true)
	_set_arena_frozen(true)
	if arena_view != null:
		var avp := avatar.global_position if avatar != null else ARENA.get_center()
		arena_view.set_resume_cue(1.0, avp)
		arena_view.queue_redraw()

func _refresh_line() -> void:
	if session == null:
		return
	var txt := session.enemy_line()
	if line_label != null:
		line_label.text = txt
	if dialogue_window != null:
		dialogue_window.set_lines(session.dialogue_lines())

func _burst_enemy_outro(v: NpcVisual, understood: bool) -> void:
	if _victory_fx == null or v == null:
		return
	var center := v.position
	var chars := ["✦", "○", "·", "∞"] if understood else ["∫", "∂", "Σ", "λ", "i", "∇", "ε", "δ"]
	var col := Color("#4cf07a") if understood else NpcVisual.COL_GOLD
	var count := 28 if understood else 42
	for k in range(count):
		var p = _victory_fx.acquire()
		p.ch = String(chars[k % chars.size()])
		p.color = col if (k % 2 == 0) else (NpcVisual.COL_GOLD if understood else NpcVisual.COL_CYAN)
		p.font_size = 16 + (k % 4) * 4
		var ang := TAU * float(k) / float(count) + randf_range(-0.2, 0.2)
		var r := randf_range(6.0, 44.0)
		p.pos = center + Vector2(cos(ang) * r, sin(ang) * r * 0.8)
		if understood:
			p.vel = Vector2(cos(ang) * 45.0, -randf_range(55.0, 120.0))
		else:
			p.vel = Vector2(cos(ang), sin(ang) - 0.25).normalized() * randf_range(95.0, 210.0)
		p.lifetime = randf_range(0.65, 0.95)
		p.delay = randf_range(0.0, 0.08)
		p.seed_value = randi()

# ---------------------------------------------------------------- 结束与结算

func finish() -> void:
	if not active:
		return
	active = false
	var reason := session.end_reason if session != null else -1
	var bid_fin := session.primary_definition().id if (session != null and session.primary_definition() != null) else "?"
	var wall_s := float(Time.get_ticks_msec() - _battle_wall_start_ms) / 1000.0
	var reason_names := ["ENEMY_DEFEATED", "UNDERSTOOD", "PLAYER_DEFEATED"]
	var rname: String = reason_names[reason] if (reason >= 0 and reason < reason_names.size()) else str(reason)
	_log_timing("FINISH %s | reason=%s | turns=%d | dodge_total=%.2fs | wall_total=%.2fs" % [
		bid_fin, rname, _turn_index + 1, _battle_dodge_time, wall_s,
	])
	if menu != null:
		menu.close()
	if health_panel != null:
		health_panel.set_session(null)
	if npc_visual != null:
		npc_visual.battle_mode = false
		npc_visual.visible = false
	clear_battle_platforms()
	set_battle_gravity(false, Vector2.DOWN)
	_clear_extra_visuals()
	_apply_battle_result(reason)
	_clear_arena_emitters()
	if field != null:
		field.reset()
	if arena_view != null:
		arena_view.set_resume_cue(0.0, Vector2.ZERO)
		arena_view.set_exit_orb(false)
	_resume_grace = 0.0
	_victory_outro_active = false
	_victory_outro_elapsed = 0.0
	if _victory_fx != null:
		_victory_fx.reset()
	if avatar != null:
		avatar.invulnerable = false
	_set_arena_frozen(false)
	_set_dim(0.0)
	set_active_visuals(false)
	if reason != BattleSession.Reason.PLAYER_DEFEATED:
		var am_end := get_node_or_null("/root/AudioManager")
		if am_end != null:
			am_end.call("restore_explore_bgm", 0.85)
	if avatar != null:
		avatar.invulnerable = false
	_set_world_frozen(false)
	# 装备的持续效果也要收尾 —— ▽ 的贴危险加速不该被带回探索里
	Progress.effects.proximity_haste = 0.0
	# 离开战斗后，未用完的级数碎片回血次数自动切回探索定时结算
	Progress.effects.in_battle = false
	_afterimages.clear()
	_push_afterimages()
	if GameState.has_mode(GameState.Mode.BATTLE):
		GameState.pop_mode_of(GameState.Mode.BATTLE)
	battle_finished.emit(reason)

	# 击败/理解大 BOSS 融合体后，在实机场景内自动衔接「融合体碎裂 -> 树消失 -> 终局开路」
	var won := reason == BattleSession.Reason.ENEMY_DEFEATED or reason == BattleSession.Reason.UNDERSTOOD
	if won and bid_fin == "fusion" and not Scenery.is_gone() and is_inside_tree() and get_parent() != null and get_parent().get_node_or_null("MapLayer") != null:
		start_story("lv0_fusion_outro")

# ---------------------------------------------------------------- 剧情舞台（复用战斗框架演出）

func is_story_active() -> bool:
	return story_active

## 以战斗舞台（压暗幕布 + 战场框 + cmd.exe 字幕窗）播放一段剧情演出；
## 可选 followup_battle：演出结束时无缝直接开战（如「摘果实 -> 融合升起 -> 融合体战」）。
func start_story(story_id: String, followup_battle: NPCDefinition = null) -> bool:
	if active or story_active or story_id == "":
		return false
	_resolve_refs()
	story_active = true
	if arena_view != null:
		arena_view.set_session(null)
		arena_view.set_arena(ARENA)
		arena_view.set_resume_cue(0.0, Vector2.ZERO)
		arena_view.visible = true
		arena_view.set_process(true)
	if health_panel != null:
		health_panel.visible = false
	if menu != null:
		menu.close()
	if avatar != null:
		avatar.global_position = ARENA.position + ARENA.size * AVATAR_SPAWN
		avatar.velocity = Vector2.ZERO
		avatar.collider_set = arena_walls()
		avatar.invulnerable = false
		avatar.reset_visual_state()
		avatar.visible = true
		avatar.set_process(true)
	if npc_visual != null:
		npc_visual.visible = false
	if dialogue_window != null:
		dialogue_window.size = Vector2(ARENA.size.x, 96.0)
		dialogue_window.position = Vector2(ARENA.position.x, ARENA.end.y + 12.0)
		dialogue_window.visible = true
	set_active_visuals(true)
	_set_dim(DIM_BATTLE)
	_set_world_frozen(true)
	if not GameState.has_mode(GameState.Mode.BATTLE):
		GameState.push_mode(GameState.Mode.BATTLE)
	if _story_stage != null:
		_story_stage.start(story_id, dialogue_window, avatar, followup_battle)
	return true

func _on_story_stage_finished(sid: String, followup: NPCDefinition) -> void:
	story_active = false
	# 若有衔接战斗（如摘果实 -> 融合体），保持黑幕与舞台，直接无缝开战
	if followup != null:
		if GameState.has_mode(GameState.Mode.BATTLE):
			GameState.pop_mode_of(GameState.Mode.BATTLE)
		story_finished.emit(sid)
		start_battle(followup)
		return

	_set_dim(0.0)
	set_active_visuals(false)
	if avatar != null:
		avatar.invulnerable = false
	_set_world_frozen(false)
	if GameState.has_mode(GameState.Mode.BATTLE):
		GameState.pop_mode_of(GameState.Mode.BATTLE)

	if sid == "lv0_fusion_outro":
		_unlock_chapter_exit()
	elif sid == "lv0_chapter_clear":
		_goto_next_chapter("lv1_entry", "start")

	story_finished.emit(sid)

func _goto_next_chapter(map_id: String, spawn_id: String) -> void:
	var host := get_parent()
	if host != null:
		var mm := host.get_node_or_null("MapManager")
		if mm != null and mm.has_method("goto"):
			mm.call("goto", map_id, spawn_id, null, 0.55)
			return
	_return_to_main_menu()

func _unlock_chapter_exit() -> void:
	# 击败融合体后树体保持完整（玩家仍可自由返回探索/商店/支线），仅解锁树顶离章之门。
	if not Scenery.is_gone():
		Progress.bump(Scenery.GONE_COUNTER)
	for road in get_tree().get_nodes_in_group("ending_road"):
		if road.has_method("activate_road"):
			road.call("activate_road")

func _return_to_main_menu() -> void:
	var host := get_parent()
	if host == null:
		return
	for n in host.get_children():
		if n.get_script() != null and String(n.get_script().get_global_name()) == "FlowDirector":
			n.call("show_main_menu")
			return

## 掷一次掉落。概率 >= 1 必掉、<= 0 必不掉，中间才真的随机 —— 这样「暂定 1.0」是无损的。
func _rolls_drop(chance: float) -> bool:
	if chance >= 1.0:
		return true
	if chance <= 0.0:
		return false
	if drop_roller.is_valid():
		return bool(drop_roller.call(chance))
	return randf() < chance

## 把战斗结果落进全局进度（支持多敌人同场：逐个按击败/理解分别结算掉落、机构卷、EXP 与刷怪上限）。
func _apply_battle_result(reason: int) -> void:
	if session == null:
		return
	var won := reason == BattleSession.Reason.ENEMY_DEFEATED or reason == BattleSession.Reason.UNDERSTOOD
	if not won:
		return
	var random_coupon_awarded := false
	for act in session.enemies:
		if act == null or act.definition == null or act.definition.id == "":
			continue
		var d: NPCDefinition = act.definition
		var act_understood: bool = act.spared or (not act.is_defeated() and reason == BattleSession.Reason.UNDERSTOOD)
		# 击败**或**理解都解锁这个单位的函数（设计：函数不走掉落，见 PHO/物品/0.md）
		var fn_id: String = d.unlocked_item_id()
		if fn_id != "":
			Progress.inventory.add(fn_id)
		# 掉落物才是碎片 / 货币，按各自的概率 —— 函数不在这里
		for item_id in d.drop_table:
			if _rolls_drop(d.drop_chance):
				Progress.inventory.add(String(item_id))
		# 货币「机构卷」防通胀：随机小怪整场只掉 1 张（不按同场只数翻倍），支线 1 张，小 BOSS 2 张，大 BOSS 3 张
		var base_coupons := 1
		match int(d.kind):
			NPCDefinition.Kind.RANDOM:
				if random_coupon_awarded:
					base_coupons = 0
				else:
					random_coupon_awarded = true
					base_coupons = 1
			NPCDefinition.Kind.BRANCH, NPCDefinition.Kind.TUTORIAL:
				base_coupons = 1
			NPCDefinition.Kind.MINI_BOSS:
				base_coupons = 2
			NPCDefinition.Kind.BOSS:
				base_coupons = 3
		if base_coupons > 0:
			Progress.add_coupons(base_coupons)
		if act_understood:
			Progress.mark_understood(d.id)
			Progress.bump("understood_count")
		else:
			Progress.mark_defeated(d.id)
			Progress.bump("defeated_count")
			if d.understood_on_defeat:
				Progress.mark_understood(d.id)
			var xp := 10
			match int(d.kind):
				NPCDefinition.Kind.TUTORIAL:
					xp = 15
				NPCDefinition.Kind.BRANCH:
					xp = 25
				NPCDefinition.Kind.MINI_BOSS:
					xp = 30
				NPCDefinition.Kind.BOSS:
					xp = 50
			Progress.gain_exp(xp)
			if int(d.kind) == NPCDefinition.Kind.RANDOM:
				Progress.record_zone_kill(_current_zone_key())

func _current_zone_key() -> String:
	var host := get_parent()
	if host != null:
		var mm := host.get_node_or_null("MapManager")
		if mm != null:
			var mid := String(mm.get("current_map_id"))
			if mid != "":
				return Progress.zone_key_for_map(mid)
	return Progress.zone_key_for_map(Progress.last_map)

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

# ------------------------------------------------ 蓝奇点重力控制与盒内平台跳跃 API

func set_battle_gravity(enabled: bool, dir: Vector2 = Vector2.DOWN) -> void:
	if avatar != null:
		avatar.arena_bounds = ARENA
		avatar.platforms = _platforms
		avatar.set_gravity_mode(enabled, dir)
	if arena_view != null and not enabled:
		arena_view.set_gravity_warning(0.0, Vector2.DOWN)

func schedule_battle_gravity(dir: Vector2, warn_sec: float = 0.60) -> void:
	if avatar != null:
		avatar.schedule_gravity_dir(dir, warn_sec)

func add_battle_platform(pos: Vector2, sz: Vector2, amp: Vector2 = Vector2.ZERO, omega: float = 0.0, phase: float = 0.0, one_way: bool = true) -> BattlePlatform:
	var bp := BattlePlatform.new()
	bp.setup(pos, sz, amp, omega, phase, one_way)
	add_child(bp)
	if arena_view != null and arena_view.get_parent() == self:
		move_child(bp, arena_view.get_index() + 1)
	_platforms.append(bp)
	if avatar != null:
		avatar.platforms = _platforms
	return bp

func clear_battle_platforms() -> void:
	for bp in _platforms:
		if is_instance_valid(bp):
			bp.queue_free()
	_platforms.clear()
	if avatar != null:
		avatar.platforms = _platforms

## 蓝奇点重力模式下，保证每枚 # 行动碎片都落在当前重力地面或踏板的可跳及高度内，绝不悬空吃不到！
func _clamp_fragment_for_gravity(frag: ActionFragment, seq: int) -> void:
	if frag == null or avatar == null or not avatar.gravity_mode:
		return
	frag.mode = ActionFragment.Mode.STATIC
	frag.vel = Vector2.ZERO
	var gd := avatar.gravity_dir
	var c := ARENA.get_center()
	if gd == Vector2.DOWN and not _platforms.is_empty() and (seq % 2 == 0):
		var bp := _platforms[seq % _platforms.size()] as BattlePlatform
		if is_instance_valid(bp):
			frag.pos = bp.global_position + Vector2(0.0, -34.0)
			return
	var alt := -1.0 if (seq % 2 == 0) else 1.0
	if gd == Vector2.DOWN:
		frag.pos = Vector2(clampf(c.x + alt * 190.0, ARENA.position.x + 80.0, ARENA.end.x - 80.0), ARENA.end.y - 54.0)
	elif gd == Vector2.UP:
		frag.pos = Vector2(clampf(c.x + alt * 190.0, ARENA.position.x + 80.0, ARENA.end.x - 80.0), ARENA.position.y + 54.0)
	elif gd == Vector2.LEFT:
		frag.pos = Vector2(ARENA.position.x + 54.0, clampf(c.y + alt * 110.0, ARENA.position.y + 70.0, ARENA.end.y - 70.0))
	else:
		frag.pos = Vector2(ARENA.end.x - 54.0, clampf(c.y + alt * 110.0, ARENA.position.y + 70.0, ARENA.end.y - 70.0))

## 第 1 关《惯性牢笼》蓝奇点重力 + 盒内三层立体平台配置（减重力至 680，满跳 155px，铺满整屏无空旷区！）
## 地面 y=600：下层 y=502（+98px）、中层 y=392（+110px）、上层 y=282（+110px），全屏三层皆可流畅登顶！
func _setup_lv1_gravity_arena(npc_id: String, phase_idx: int) -> void:
	clear_battle_platforms()
	_grav_shift_interval = 0.0
	_grav_shift_timer = 0.0
	_grav_shift_idx = 0
	var c := ARENA.get_center()
	var floor_y := ARENA.end.y
	match npc_id:
		"non_inertial":
			set_battle_gravity(true, Vector2.DOWN)
			add_battle_platform(Vector2(c.x - 240.0, floor_y - 98.0), Vector2(180.0, 14.0), Vector2(28.0, 0.0), 1.4, 0.0)
			add_battle_platform(Vector2(c.x + 240.0, floor_y - 98.0), Vector2(180.0, 14.0), Vector2(28.0, 0.0), 1.4, PI)
			add_battle_platform(Vector2(c.x, floor_y - 208.0), Vector2(200.0, 14.0))
			add_battle_platform(Vector2(c.x - 230.0, floor_y - 314.0), Vector2(170.0, 14.0))
			add_battle_platform(Vector2(c.x + 230.0, floor_y - 314.0), Vector2(170.0, 14.0))
			_grav_shift_interval = 6.2 if phase_idx >= 1 else 7.8
			_grav_shift_timer = _grav_shift_interval
		"hemisphere":
			set_battle_gravity(true, Vector2.DOWN)
			add_battle_platform(Vector2(c.x - 280.0, floor_y - 98.0), Vector2(175.0, 14.0))
			add_battle_platform(Vector2(c.x + 280.0, floor_y - 98.0), Vector2(175.0, 14.0))
			add_battle_platform(Vector2(c.x - 140.0, floor_y - 204.0), Vector2(170.0, 14.0), Vector2(24.0, 0.0), 1.3, 0.0)
			add_battle_platform(Vector2(c.x + 140.0, floor_y - 204.0), Vector2(170.0, 14.0), Vector2(24.0, 0.0), 1.3, PI)
			add_battle_platform(Vector2(c.x, floor_y - 310.0), Vector2(185.0, 14.0))
		"lagrangian":
			# 双势阱 W 形五板立体结构：填满中上屏，左右双势阱与中央势垒形成完整跳跃动线！
			set_battle_gravity(true, Vector2.DOWN)
			add_battle_platform(Vector2(c.x - 260.0, floor_y - 98.0), Vector2(185.0, 14.0))
			add_battle_platform(Vector2(c.x + 260.0, floor_y - 98.0), Vector2(185.0, 14.0))
			add_battle_platform(Vector2(c.x, floor_y - 208.0), Vector2(195.0, 14.0), Vector2(54.0, 0.0), 1.5, 0.0)
			add_battle_platform(Vector2(c.x - 250.0, floor_y - 316.0), Vector2(180.0, 14.0))
			add_battle_platform(Vector2(c.x + 250.0, floor_y - 316.0), Vector2(180.0, 14.0))
		"accel_boss":
			if phase_idx >= 1:
				set_battle_gravity(true, Vector2.DOWN)
				var w_spd := 2.0 if phase_idx >= 2 else 1.4
				add_battle_platform(Vector2(c.x - 250.0, floor_y - 98.0), Vector2(180.0, 14.0), Vector2(34.0, 0.0), w_spd, 0.0)
				add_battle_platform(Vector2(c.x + 250.0, floor_y - 98.0), Vector2(180.0, 14.0), Vector2(34.0, 0.0), w_spd, PI)
				add_battle_platform(Vector2(c.x, floor_y - 208.0), Vector2(190.0, 14.0), Vector2(0.0, 22.0), w_spd, PI * 0.5)
				add_battle_platform(Vector2(c.x - 230.0, floor_y - 316.0), Vector2(170.0, 14.0))
				add_battle_platform(Vector2(c.x + 230.0, floor_y - 316.0), Vector2(170.0, 14.0))
				_grav_shift_interval = 5.2 if phase_idx >= 2 else 6.4
				_grav_shift_timer = _grav_shift_interval
			else:
				set_battle_gravity(false, Vector2.DOWN)
		_:
			set_battle_gravity(false, Vector2.DOWN)

func _step_battle_platforms(delta: float) -> void:
	for bp in _platforms:
		if is_instance_valid(bp) and bp is BattlePlatform:
			(bp as BattlePlatform).step_platform(delta)
	if arena_view != null and avatar != null:
		arena_view.set_gravity_warning(avatar.gravity_warn_ratio(), avatar.pending_gravity_dir)

## 同步打印并追加写入项目根目录 .battle_timing.log（已加入 .gitignore）
func _log_timing(msg: String) -> void:
	var stamp := Time.get_time_string_from_system()
	var line := "[%s] [BattleTiming] %s" % [stamp, msg]
	print(line)
	var path := ProjectSettings.globalize_path("res://.battle_timing.log")
	var f: FileAccess
	if FileAccess.file_exists(path):
		f = FileAccess.open(path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_line(line)
		f.close()
