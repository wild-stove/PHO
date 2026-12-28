class_name RandomEncounter
extends Node
## 第 0 关大地图随机小怪遭遇器（按 PHO/Lv3/Lv3-0.md 区域密度设计）：
##   - 根区 (lv0_root) 与 4 个侧枝 BOSS 房 (lv0_branch_*)：安全区，不刷随机小怪
##   - 低层树干 / 低层树冠 / 树枝过道：轻度遭遇（约每移动 950px 触发，战后冷却 14s）
##   - 中层 / 高层树干与树冠：遭遇概率提高（约每移动 680px 触发，战后冷却 11s）
##   - 公平保护：只在 OVERWORLD 实际移动时累计步距；不与存档点/传送门/剧情战斗重叠触发；不连刷同一只小怪。

const MOB_PATHS := [
	"res://data/npc/series.tres",
	"res://data/npc/diff.tres",
	"res://data/npc/remainder.tres",
	"res://data/npc/product.tres",
]

## 按地图返回 {step_min, step_max, cooldown}；空字典表示安全区不遇敌
const ZONE_RATES := {
	"lv0_trunk_low": {"step_min": 820.0, "step_max": 1200.0, "cooldown": 14.0},
	"lv0_lower": {"step_min": 780.0, "step_max": 1150.0, "cooldown": 13.0},
	"lv0_twig_matrix": {"step_min": 850.0, "step_max": 1250.0, "cooldown": 14.0},
	"lv0_twig_epsdelta": {"step_min": 800.0, "step_max": 1180.0, "cooldown": 13.0},
	"lv0_trunk_mid": {"step_min": 600.0, "step_max": 900.0, "cooldown": 11.0},
	"lv0_mid": {"step_min": 560.0, "step_max": 860.0, "cooldown": 11.0},
	"lv0_twig_grad": {"step_min": 640.0, "step_max": 940.0, "cooldown": 12.0},
	"lv0_trunk_high": {"step_min": 580.0, "step_max": 880.0, "cooldown": 11.0},
	"lv0_twig_contour": {"step_min": 620.0, "step_max": 920.0, "cooldown": 12.0},
	"lv0_upper": {"step_min": 640.0, "step_max": 960.0, "cooldown": 12.0},
}

const SAFE_TRIGGER_DIST := 88.0

@export var enabled: bool = true

var map_manager: Node = null
var battle_layer: BattleLayer = null
var player: Node2D = null

var _rng := RandomNumberGenerator.new()
var _mobs: Array[NPCDefinition] = []
var _last_mob_id: String = ""
var _last_pos: Vector2 = Vector2.ZERO
var _has_last_pos: bool = false
var _dist_acc: float = 0.0
var _threshold: float = 900.0
var _cooldown: float = 4.0
var _last_map_id: String = ""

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
	_cooldown = float(cfg.get("cooldown", 12.0))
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
		# 刚进新图给 2.5 秒喘息，不刚踩传送门就撞怪
		_cooldown = maxf(_cooldown, 2.5)
		return

	var cfg := _zone_cfg(map_id)
	if cfg.is_empty():
		return
	# 参考 Undertale「但谁也没有来」：该章节随机小怪击杀数达上限后停止遇敌，杜绝无限刷级
	var zkey := Progress.zone_key_for_map(map_id)
	if Progress.is_zone_exhausted(zkey):
		return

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
	if _dist_acc < _threshold:
		return
	if _is_near_safe_node(ppos):
		return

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

func _pick_mob() -> NPCDefinition:
	if _mobs.size() == 1:
		return _mobs[0]
	var pool: Array[NPCDefinition] = []
	for m in _mobs:
		if m.id != _last_mob_id:
			pool.append(m)
	if pool.is_empty():
		pool = _mobs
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
	if battle_layer.has_method("start_group_battle"):
		battle_layer.start_group_battle(group)
	else:
		battle_layer.start_battle(group[0])
