class_name RandomEncounter
extends Node
## 第 0 关大地图随机小怪遭遇器（按过渡段刷怪、NPC 房间安全口径）：
##   - 所有含固定 NPC / BOSS / 商店 / 剧情的房间（lv0_root / lv0_lower / lv0_mid / lv0_upper / lv0_branch_*）：
##     完全不刷随机小怪，避免在交互或 Boss 战前被打断。
##   - 纯过渡树干段（lv0_trunk_low / mid / high）与树枝通道（lv0_twig_*）：
##     作为专属遇敌区提高刷怪频率（随高度递进），充实攀爬与进出侧枝的节奏。
##   - 公平保护：只在 OVERWORLD 实际移动时累计步距；不与存档点/传送门重叠触发；不连刷同一只小怪。

const MOB_PATHS := [
	"res://data/npc/series.tres",
	"res://data/npc/diff.tres",
	"res://data/npc/remainder.tres",
	"res://data/npc/product.tres",
]

const MOB_PATHS_LV1 := [
	"res://data/npc/lv1_friction.tres",
	"res://data/npc/lv1_constraint.tres",
	"res://data/npc/lv1_coord_q.tres",
	"res://data/npc/lv1_mom_p.tres",
]

## 按地图返回 {step_min, step_max, cooldown}；未列出（空字典）表示含 NPC 的安全区，不遇敌
const ZONE_RATES := {
	"lv0_trunk_low":    {"step_min": 520.0, "step_max": 760.0, "cooldown": 8.0},
	"lv0_twig_matrix":  {"step_min": 520.0, "step_max": 760.0, "cooldown": 8.0},
	"lv0_twig_grad":    {"step_min": 460.0, "step_max": 680.0, "cooldown": 7.5},
	"lv0_trunk_mid":    {"step_min": 420.0, "step_max": 640.0, "cooldown": 7.0},
	"lv0_twig_epsdelta":{"step_min": 460.0, "step_max": 680.0, "cooldown": 7.5},
	"lv0_trunk_high":   {"step_min": 400.0, "step_max": 620.0, "cooldown": 7.0},
	"lv0_twig_contour": {"step_min": 440.0, "step_max": 660.0, "cooldown": 7.0},
	"lv1_corr_1":       {"step_min": 180.0, "step_max": 290.0, "cooldown": 2.8},
	"lv1_corr_2":       {"step_min": 180.0, "step_max": 290.0, "cooldown": 2.8},
	"lv1_h_corr":       {"step_min": 190.0, "step_max": 300.0, "cooldown": 2.8},
}

const SAFE_TRIGGER_DIST := 88.0
## UT 风格暗雷前兆：停步 + 头顶 [ ! ] 气泡时长（秒），彻底告别猝不及防进战
const ALERT_DURATION := 0.58

class _AlertBubble extends Node2D:
	var glyph: String = "!"
	var accent: Color = Color("#ff5c6c")
	var age: float = 0.0

	func _process(delta: float) -> void:
		age += delta
		queue_redraw()

	func _draw() -> void:
		var f := NpcVisual._font()
		var pop := clampf(age / 0.10, 0.0, 1.0)
		var sc := lerpf(0.6, 1.08, pop) if pop < 1.0 else (1.0 + 0.04 * sin(age * 18.0))
		var bw := 32.0 * sc
		var bh := 26.0 * sc
		var r := Rect2(-bw * 0.5, -bh - 6.0, bw, bh)
		# 气泡底与锐利边框 + 底部小尖角
		draw_rect(r, Color(0.98, 0.98, 1.0, 0.96), true)
		draw_rect(r, Color(0.06, 0.08, 0.14, 1.0), false, 2.2)
		var tail := PackedVector2Array([
			Vector2(-4.0, -6.0), Vector2(4.0, -6.0), Vector2(0.0, 0.0)
		])
		draw_colored_polygon(tail, Color(0.98, 0.98, 1.0, 0.96))
		var gw := f.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(f, Vector2(-gw * 0.5, r.position.y + bh * 0.76), glyph,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, accent)

@export var enabled: bool = true

var map_manager: Node = null
var battle_layer: BattleLayer = null
var player: Node2D = null

var _rng := RandomNumberGenerator.new()
var _mobs: Array[NPCDefinition] = []
var _mobs_lv1: Array[NPCDefinition] = []
var _last_mob_id: String = ""
var _last_pos: Vector2 = Vector2.ZERO
var _has_last_pos: bool = false
var _dist_acc: float = 0.0
var _threshold: float = 900.0
var _cooldown: float = 4.0
var _last_map_id: String = ""
var _alert_active: bool = false
var _alert_timer: float = 0.0
var _alert_bubble: _AlertBubble = null
var _pending_group: Array[NPCDefinition] = []
var _pending_exhausted_zkey: String = ""

func _ready() -> void:
	_rng.randomize()
	_load_mobs()
	_resolve_refs()

func _load_mobs() -> void:
	_mobs.clear()
	for p in MOB_PATHS:
		if ResourceLoader.exists(p):
			var d := load(p) as NPCDefinition
			if d != null:
				_mobs.append(d)
	_mobs_lv1.clear()
	for p in MOB_PATHS_LV1:
		if ResourceLoader.exists(p):
			var d := load(p) as NPCDefinition
			if d != null:
				_mobs_lv1.append(d)

func _resolve_refs() -> void:
	var host := get_parent()
	if host != null:
		if map_manager == null:
			map_manager = host.get_node_or_null("MapManager")
		if battle_layer == null:
			battle_layer = host.get_node_or_null("BattleLayer") as BattleLayer
		if player == null:
			player = host.get_node_or_null("EntityLayer/Player") as Node2D
	if battle_layer != null and not battle_layer.battle_finished.is_connected(_on_battle_finished):
		battle_layer.battle_finished.connect(_on_battle_finished)

func _on_battle_finished(_reason: int) -> void:
	var cfg := _zone_cfg(_current_map_id())
	_cooldown = float(cfg.get("cooldown", 3.5))
	_dist_acc = 0.0
	_roll_threshold(cfg)
	_has_last_pos = false

func _current_map_id() -> String:
	if map_manager == null:
		return ""
	return String(map_manager.get("current_map_id"))

func _zone_cfg(map_id: String) -> Dictionary:
	return ZONE_RATES.get(map_id, {})

func _roll_threshold(cfg: Dictionary) -> void:
	if cfg.is_empty():
		_threshold = 900.0
		return
	_threshold = _rng.randf_range(float(cfg["step_min"]), float(cfg["step_max"]))

func _process(delta: float) -> void:
	if not enabled or _mobs.is_empty():
		return
	if map_manager == null or battle_layer == null or player == null:
		_resolve_refs()
		if map_manager == null or battle_layer == null or player == null:
			return
	# 正在播放 UT 风格 [!] 遇敌前兆停顿
	if _alert_active:
		_alert_timer -= delta
		if _alert_timer <= 0.0:
			_finish_alert()
		return
	if GameState.top() != GameState.Mode.OVERWORLD or battle_layer.is_active():
		_has_last_pos = false
		return
	if map_manager.has_method("is_switching") and bool(map_manager.call("is_switching")):
		_has_last_pos = false
		return

	var map_id := _current_map_id()
	if map_id != _last_map_id:
		_last_map_id = map_id
		_dist_acc = 0.0
		_has_last_pos = false
		var new_cfg := _zone_cfg(map_id)
		_roll_threshold(new_cfg)
		# 进新图直接重置为 0.7s 短喘息（绝不沿用上一张非刷怪图 BOSS 战残余的 12s 冷却！）
		_cooldown = 0.7
		return

	var cfg := _zone_cfg(map_id)
	if cfg.is_empty():
		return
	var zkey := Progress.zone_key_for_map(map_id)
	var exhausted := Progress.is_zone_exhausted(zkey)

	if _cooldown > 0.0:
		_cooldown = maxf(_cooldown - delta, 0.0)

	var ppos := player.global_position
	if not _has_last_pos:
		_last_pos = ppos
		_has_last_pos = true
		return

	var step := ppos.distance_to(_last_pos)
	_last_pos = ppos
	# 忽略传送跳变与原地微抖
	if step < 0.5 or step > 220.0:
		return
	if _cooldown > 0.0:
		return

	_dist_acc += step
	var req := _threshold * (1.5 if exhausted else 1.0)
	if _dist_acc < req:
		return
	if _is_near_safe_node(ppos):
		return

	if exhausted:
		_trigger_exhausted_feedback(zkey, cfg)
	else:
		_trigger_random_mob(cfg)

func _is_near_safe_node(ppos: Vector2) -> bool:
	var cur_map: Node = map_manager.get("current_map")
	if cur_map == null or not is_instance_valid(cur_map):
		return false
	for ch in cur_map.get_children():
		if not (ch is Node2D):
			continue
		var sc: Script = ch.get_script()
		if sc == null:
			continue
		var gn := String(sc.get_global_name())
		if gn == "SavePoint" or gn == "Portal" or gn == "BattleTrigger":
			if (ch as Node2D).global_position.distance_to(ppos) < SAFE_TRIGGER_DIST:
				return true
	return false

func _active_mob_pool() -> Array[NPCDefinition]:
	if _current_map_id().begins_with("lv1_") and not _mobs_lv1.is_empty():
		return _mobs_lv1
	return _mobs

func _pick_mob() -> NPCDefinition:
	var src := _active_mob_pool()
	if src.size() == 1:
		return src[0]
	var pool: Array[NPCDefinition] = []
	for m in src:
		if m.id != _last_mob_id:
			pool.append(m)
	if pool.is_empty():
		pool = src
	var chosen := pool[_rng.randi() % pool.size()]
	_last_mob_id = chosen.id
	return chosen

func _trigger_random_mob(cfg: Dictionary) -> void:
	var map_id := _current_map_id()
	# 低层区域 2 只小怪同刷，中高层区域 2~3 只小怪同刷（形成真正威胁与目标选择决策）
	var is_upper := map_id in ["lv0_trunk_mid", "lv0_mid", "lv0_twig_grad", "lv0_trunk_high", "lv0_twig_contour", "lv0_upper"]
	var count := 3 if (is_upper and _rng.randf() < 0.45) else 2
	var group: Array[NPCDefinition] = []
	for _i in range(count):
		group.append(_pick_mob())
	_dist_acc = 0.0
	_cooldown = float(cfg.get("cooldown", 12.0))
	_roll_threshold(cfg)
	_begin_alert(group, "", "!", Color("#e63946"), ALERT_DURATION)

## 参考 Undertale「但谁也没有来」：题都做完后，首次弹出 cmd 对话明确告知，后续轻量 toast 提醒不打断走路
func _trigger_exhausted_feedback(zkey: String, cfg: Dictionary) -> void:
	_dist_acc = 0.0
	_cooldown = float(cfg.get("cooldown", 10.0)) * 1.4
	_roll_threshold(cfg)
	var notice_key := "exhaust_notice_" + zkey
	if Progress.count(notice_key) <= 0:
		Progress.bump(notice_key)
		_begin_alert([], zkey, "…", Color("#5c6882"), 0.42)
	else:
		var bar := get_tree().get_first_node_in_group("world_cmd_bar")
		if bar != null and bar.has_method("show_toast"):
			bar.call("show_toast", "……这片区域已经没有未解的题了。", Color("#8a95b4"), 2.4)

func _begin_alert(group: Array[NPCDefinition], exhausted_zkey: String, glyph: String, col: Color, dur: float) -> void:
	_pending_group = group
	_pending_exhausted_zkey = exhausted_zkey
	_alert_active = true
	_alert_timer = dur
	# 冻结玩家移动，让玩家看清头顶 [!] 气泡
	if player != null:
		player.set_process(false)
		if player.get("velocity") != null:
			player.set("velocity", Vector2.ZERO)
		_alert_bubble = _AlertBubble.new()
		_alert_bubble.glyph = glyph
		_alert_bubble.accent = col
		_alert_bubble.position = Vector2(0.0, -34.0)
		_alert_bubble.z_index = 40
		player.add_child(_alert_bubble)
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if not group.is_empty():
			am.call("play_sfx", "catch_hash", -4.0, 1.38)
		else:
			am.call("play_sfx", "voice_blip", -10.0, 0.72)

func _finish_alert() -> void:
	_alert_active = false
	if _alert_bubble != null and is_instance_valid(_alert_bubble):
		_alert_bubble.queue_free()
	_alert_bubble = null
	if player != null:
		player.set_process(true)
	if not _pending_group.is_empty():
		var g := _pending_group
		_pending_group = []
		if battle_layer != null:
			if battle_layer.has_method("start_group_battle"):
				battle_layer.start_group_battle(g)
			else:
				battle_layer.start_battle(g[0])
	elif _pending_exhausted_zkey != "":
		_pending_exhausted_zkey = ""
		var bar := get_tree().get_first_node_in_group("world_cmd_bar")
		if bar != null and bar.has_method("show_lines"):
			bar.call("show_lines", "观测", PackedStringArray(["* ……但是，这片区域已经没有未解的题了。"]))
