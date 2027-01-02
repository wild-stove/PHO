extends Node
## 全局进度 —— 跨关卡持久化的唯一数据源。
##
## 只存"事实"（理解过谁、收集了什么、累积了什么权重、地图里发生过什么），
## 不存"表现"（台词、动画、UI 状态）。表现层从事实推导。
##
## 存档分槽位（见 §2.10）：主界面的「读取存档」和死亡后的「回到存档选择」都用它。
## 槽位只服务于「战斗密集时的玩家状态」（Lv1-修正 第 8 条），不做别的事。

const SAVE_DIR := "user://saves"
const SLOT_COUNT := 3

# ------------------------------------------------ 持久事实（入档）

## 分叉要用到「这个单位是怎么被解决的」，所以两种结局**分开记**：
##   understood —— 选了「理解」（唯一算「已理解」的）
##   defeated   —— 用「暴算」打掉的
## 两者可以同时为真（先暴算、后来又打赢一次并选择理解），查询时「理解」优先。
var understood: Dictionary = {}                 # npc_id -> true
var defeated: Dictionary = {}                   # npc_id -> true
## 「这一场打过了」—— 键是**战斗对象**的 id（BattleDefinition.id），不是 npc_id。
## 与上面两个字典分开，因为它们是不同层的事实（见 battle/battle_definition.gd 的说明）。
var battles_done: Dictionary = {}                # battle_id -> true
## 背包。**函数和碎片都装在这里，都是物品** —— 与理解 / 击败记录无关，
## 放这里是只因为它要入档。（设计定稿：物品独立存储，不和进度挂钩。）
var inventory: Inventory = Inventory.new()

## 碎片换来的临时状态。**刻意不入档** —— 见 ⟨PlayerEffects⟩ 的说明。
var effects: PlayerEffects = PlayerEffects.new()
var reach: Dictionary = {}                      # 通用计数器 key -> int
var ending_weights: Dictionary = {}             # 结局权重累积（最终A/B/C）

## 地图内节点的状态：map_id -> { state_id -> Dictionary }
var map_states: Dictionary = {}
## 玩家当前所在地图与落点，读档回到原位
var last_map: String = ""
var last_spawn: String = ""
## 存档那一刻玩家的精确位置。读档要回到原位，而不是回到 spawn 点。
var last_pos: Vector2 = Vector2.ZERO
var has_last_pos: bool = false

## 玩家血量与等级 —— **全局且入档**。
## 参考 Undertale：仅「暴算」击杀获得经验并提升 LV（主要提升血量上限 + 微幅暴算伤害）；
## 走「理解」路线不涨 LV，但额外获得「机构卷」以商店碎片续航。
## 面向 8 章长线拉平并保留暴算线「越算越顺手」的正反馈：
## 第 0 章全暴算约到 LV 4（32 HP / +0.24），0+1 章全暴算约到 LV 5（36 HP / +0.32）。
const LV_THRESHOLDS := [0, 80, 200, 380, 620, 920, 1280, 1700]
const LV_OVERFLOW_STEP := 500
const LV_HP_STEP := 4.0
const LV_ATK_STEP := 0.08

## 区域随机小怪击杀上限（参考 Undertale「但谁也没有来」：防止玩家在同一章节无限刷小怪变强）
const ZONE_KILL_CAPS := {
	"lv0": 16,
	"lv1": 20,
}

var player_max_hp: float = 20.0
var player_hp: float = 20.0
var player_lv: int = 1
var player_exp: int = 0
## 玩家起名（入档持久化，默认 "x"）
var player_name: String = "x"
## 跨档累加的死亡次数（Σ 累加 Meta 计数）
var death_count: int = 0
## 本次死亡的对手 id（不入档，用于死亡台词特判）
var last_death_enemy_id: String = ""
## 货币「机构卷」（PHO/物品/0.md 第六节）：战斗掉落、理解额外 +1，在商店购买碎片
var coupons: int = 0
## 各章节/区域的随机小怪暴算击杀计数（zone_key -> int），入档持久化
var zone_kills: Dictionary = {}
## 第 1 关路线锁定（"" = 未定；"main" = 牛顿力学主线；"hidden" = 分析力学隐藏线），一经锁定不可逆
var lv1_route: String = ""

## 最近一次存 / 读的槽位；-1 = 还没选过
var current_slot: int = -1

# ------------------------------------------------ 战斗内临时值（不入档）

var understanding: float = 0.0                  # u：当前战斗的理解进度 0~1

func reset_run() -> void:
	understood.clear()
	defeated.clear()
	resolution_log.clear()
	inventory.clear()
	reach.clear()
	ending_weights.clear()
	map_states.clear()
	last_map = ""
	last_spawn = ""
	last_pos = Vector2.ZERO
	has_last_pos = false
	player_max_hp = 20.0
	player_hp = player_max_hp
	player_lv = 1
	player_exp = 0
	player_name = "x"
	last_death_enemy_id = ""
	coupons = 0
	zone_kills.clear()
	lv1_route = ""
	effects.clear()
	understanding = 0.0
	current_slot = -1
	battles_done.clear()

# ------------------------------------------------ 理解

## 单位被解决的方式。分叉判断请用 resolution_of()，不要自己拼两个字典。
enum Resolution { NONE, DEFEATED, UNDERSTOOD }

## **按发生顺序**记下每一次「理解 / 暴算」。
## 两个字典只回答「现在是什么状态」，这个流水回答「都发生过什么、先后如何」——
## 结局权重还没定，所以现在先只记录，不做任何计算。
var resolution_log: Array = []      # [{id: String, kind: int}]

func log_resolution(npc_id: String, kind: int) -> void:
	resolution_log.append({"id": npc_id, "kind": kind})

func resolution_event_count() -> int:
	return resolution_log.size()

## 按顺序列出某一种结局的 id（可重复 —— 同一个单位被解决两次就有两条）。
func resolution_events_of(kind: int) -> Array:
	var out: Array = []
	for e in resolution_log:
		if int(e["kind"]) == kind:
			out.append(String(e["id"]))
	return out

func last_resolution() -> Dictionary:
	return resolution_log.back() if not resolution_log.is_empty() else {}

## ------------------------------------------------ 战斗对象状态

func mark_battle_done(battle_id: String) -> void:
	if battle_id != "":
		battles_done[battle_id] = true

func is_battle_done(battle_id: String) -> bool:
	return battles_done.has(battle_id)

const LV1_NAMED_NPCS := [
	"forced_osc", "ang_momentum", "non_inertial",
	"rolling", "coupled_osc", "hemisphere", "accel_boss",
	"virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket",
]

const LV1_MAIN_LOCK_NPCS := ["ang_momentum", "non_inertial", "coupled_osc", "hemisphere", "accel_boss"]
const LV1_HIDDEN_LOCK_NPCS := ["virtual_work", "lagrangian", "hamilton_jacobi", "poisson_bracket", "fake_a"]

func _on_npc_resolved_hooks(npc_id: String) -> void:
	if LV1_MAIN_LOCK_NPCS.has(npc_id):
		lock_lv1_route("main")
	elif LV1_HIDDEN_LOCK_NPCS.has(npc_id):
		lock_lv1_route("hidden")
	if inventory.equip_capacity < 4:
		var cnt := 0
		for id in LV1_NAMED_NPCS:
			if is_resolved(String(id)):
				cnt += 1
		if cnt >= 2:
			inventory.equip_capacity = 4

func mark_understood(npc_id: String) -> void:
	understood[npc_id] = true
	log_resolution(npc_id, Resolution.UNDERSTOOD)
	_on_npc_resolved_hooks(npc_id)

func mark_defeated(npc_id: String) -> void:
	defeated[npc_id] = true
	log_resolution(npc_id, Resolution.DEFEATED)
	_on_npc_resolved_hooks(npc_id)

## 只有「理解」才算已理解 —— 「暴算」不算（这是刻意的，见 §2.x 分叉设计）。
func is_understood(npc_id: String) -> bool:
	return understood.has(npc_id)

func is_defeated(npc_id: String) -> bool:
	return defeated.has(npc_id)

func is_resolved(npc_id: String) -> bool:
	return is_understood(npc_id) or is_defeated(npc_id)

## 「理解」优先于「暴算」。
func resolution_of(npc_id: String) -> int:
	if is_understood(npc_id):
		return Resolution.UNDERSTOOD
	if is_defeated(npc_id):
		return Resolution.DEFEATED
	return Resolution.NONE

## 给分叉用的一张表：npc_id -> Resolution。
func resolutions() -> Dictionary:
	var out: Dictionary = {}
	for id in defeated:
		out[id] = Resolution.DEFEATED
	for id in understood:
		out[id] = Resolution.UNDERSTOOD
	return out

## 按解决方式筛出 id 列表（分叉条件常写成「理解过的有哪几个」）。
func ids_with_resolution(want: int) -> Array:
	var out: Array = []
	var table := resolutions()
	for id in table:
		if int(table[id]) == want:
			out.append(id)
	out.sort()
	return out

# ------------------------------------------------ 函数库

## 往背包里加东西。函数与碎片走同一条路 —— 都是物品。
func add_item(item_id: String, n: int = 1) -> int:
	return inventory.add(item_id, n)

func has_item(item_id: String, n: int = 1) -> bool:
	return inventory.has(item_id, n)

# ------------------------------------------------ 权重与计数

func add_weight(key: String, amount: float) -> void:
	ending_weights[key] = float(ending_weights.get(key, 0.0)) + amount

func weight(key: String) -> float:
	return float(ending_weights.get(key, 0.0))

func bump(counter: String, amount: int = 1) -> int:
	var v := int(reach.get(counter, 0)) + amount
	reach[counter] = v
	return v

func count(counter: String) -> int:
	return int(reach.get(counter, 0))

# ------------------------------------------------ 地图状态

func set_map_state(map_id: String, data: Dictionary) -> void:
	if data.is_empty():
		map_states.erase(map_id)
	else:
		map_states[map_id] = data

func map_state(map_id: String) -> Dictionary:
	return map_states.get(map_id, {})

# ------------------------------------------------ 序列化

func to_dict() -> Dictionary:
	return {
		"understood": understood.duplicate(true),
		"defeated": defeated.duplicate(true),
		"battles_done": battles_done.duplicate(true),
		"resolution_log": resolution_log.duplicate(true),
		"inventory": inventory.to_dict(),
		"reach": reach.duplicate(true),
		"ending_weights": ending_weights.duplicate(true),
		"map_states": map_states.duplicate(true),
		"last_map": last_map,
		"last_spawn": last_spawn,
		"last_pos": last_pos,
		"has_last_pos": has_last_pos,
		"player_hp": player_hp,
		"player_max_hp": player_max_hp,
		"player_lv": player_lv,
		"player_exp": player_exp,
		"player_name": player_name,
		"death_count": death_count,
		"coupons": coupons,
		"zone_kills": zone_kills.duplicate(true),
		"lv1_route": lv1_route,
	}

func apply_dict(d: Dictionary) -> void:
	reset_run()
	understood = (d.get("understood", {}) as Dictionary).duplicate(true)
	defeated = (d.get("defeated", {}) as Dictionary).duplicate(true)
	battles_done = (d.get("battles_done", {}) as Dictionary).duplicate(true)
	resolution_log = (d.get("resolution_log", []) as Array).duplicate(true)
	inventory.apply_dict(d.get("inventory", {}))
	reach = (d.get("reach", {}) as Dictionary).duplicate(true)
	ending_weights = (d.get("ending_weights", {}) as Dictionary).duplicate(true)
	map_states = (d.get("map_states", {}) as Dictionary).duplicate(true)
	last_map = String(d.get("last_map", ""))
	last_spawn = String(d.get("last_spawn", ""))
	last_pos = d.get("last_pos", Vector2.ZERO)
	has_last_pos = bool(d.get("has_last_pos", false))
	player_max_hp = float(d.get("player_max_hp", 20.0))
	player_hp = float(d.get("player_hp", player_max_hp))
	player_lv = maxi(int(d.get("player_lv", 1)), 1)
	player_exp = maxi(int(d.get("player_exp", 0)), 0)
	player_name = String(d.get("player_name", "x"))
	if player_name.strip_edges() == "":
		player_name = "x"
	death_count = maxi(death_count, int(d.get("death_count", 0)))
	coupons = int(d.get("coupons", 0))
	zone_kills = (d.get("zone_kills", {}) as Dictionary).duplicate(true)
	var saved_route := String(d.get("lv1_route", ""))
	lv1_route = saved_route if (saved_route == "main" or saved_route == "hidden") else ""

func format_text(s: String) -> String:
	var nm := player_name if player_name.strip_edges() != "" else "x"
	return s.replace("{name}", nm)

func record_death(enemy_id: String = "") -> int:
	death_count += 1
	last_death_enemy_id = enemy_id
	_save_meta_deaths()
	return death_count

func _ready() -> void:
	_load_meta_deaths()

func _meta_path() -> String:
	return "%s/meta.cfg" % SAVE_DIR

func _load_meta_deaths() -> void:
	var path := _meta_path()
	if not FileAccess.file_exists(path):
		return
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		death_count = maxi(death_count, int(cfg.get_value("meta", "death_count", 0)))

func _save_meta_deaths() -> void:
	ensure_dir()
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "death_count", death_count)
	cfg.save(_meta_path())

# ------------------------------------------------ 玩家状态

## 回满血。存档点调用 —— 这正是存档点存在的理由。
func restore_hp() -> void:
	player_hp = player_max_hp

func heal(amount: float) -> float:
	if amount <= 0.0:
		return player_hp
	player_hp = clampf(player_hp + amount, 0.0, player_max_hp)
	return player_hp

func is_player_down() -> bool:
	return player_hp <= 0.0

func add_coupons(n: int) -> int:
	if n > 0:
		coupons += n
	return coupons

func spend_coupons(n: int) -> bool:
	if n <= 0 or coupons < n:
		return false
	coupons -= n
	return true

## 仅在「暴算」击杀后获得经验；升级时提高血量上限并回复新增血量，同时提高暴算基础伤害。
func gain_exp(amount: int) -> int:
	if amount <= 0:
		return 0
	player_exp += amount
	var target_lv := _level_for_exp(player_exp)
	var gained := maxi(target_lv - player_lv, 0)
	if gained > 0:
		player_lv = target_lv
		player_max_hp += float(gained) * LV_HP_STEP
		player_hp = minf(player_hp + float(gained) * LV_HP_STEP, player_max_hp)
	return gained

func _level_for_exp(xp: int) -> int:
	var lv := 1
	for i in range(1, LV_THRESHOLDS.size()):
		if xp >= int(LV_THRESHOLDS[i]):
			lv = i + 1
	var top := int(LV_THRESHOLDS[LV_THRESHOLDS.size() - 1])
	if xp > top:
		lv = LV_THRESHOLDS.size() + int((xp - top) / LV_OVERFLOW_STEP)
	return lv

func exp_to_next_level() -> int:
	var next_req := 0
	if player_lv < LV_THRESHOLDS.size():
		next_req = int(LV_THRESHOLDS[player_lv])
	else:
		next_req = int(LV_THRESHOLDS[LV_THRESHOLDS.size() - 1]) + (player_lv - LV_THRESHOLDS.size() + 1) * LV_OVERFLOW_STEP
	return maxi(next_req - player_exp, 0)

func lv_attack_bonus() -> float:
	return float(maxi(player_lv - 1, 0)) * LV_ATK_STEP

# ------------------------------------------------ 区域刷怪上限（防无限刷级）

static func zone_key_for_map(map_id: String) -> String:
	if map_id == "":
		return "lv0"
	var parts := map_id.split("_")
	return parts[0] if not parts.is_empty() and parts[0] != "" else "lv0"

func zone_kill_cap(zone_key: String) -> int:
	return int(ZONE_KILL_CAPS.get(zone_key, 8))

func zone_kill_count(zone_key: String) -> int:
	return int(zone_kills.get(zone_key, 0))

func record_zone_kill(zone_key: String) -> int:
	var k := zone_key if zone_key != "" else "lv0"
	var v := zone_kill_count(k) + 1
	zone_kills[k] = v
	return v

func zone_remaining_kills(zone_key: String) -> int:
	return maxi(zone_kill_cap(zone_key) - zone_kill_count(zone_key), 0)

func is_zone_exhausted(zone_key: String) -> bool:
	return zone_kill_count(zone_key) >= zone_kill_cap(zone_key)

# ------------------------------------------------ 第 1 关路线锁定与单门商店绑定

## 永久锁定第 1 关路线（仅接受 "main" 或 "hidden"）。一经锁定不可覆盖，返回是否本次成功锁定。
func lock_lv1_route(route: String) -> bool:
	if route != "main" and route != "hidden":
		return false
	if lv1_route != "":
		return false
	lv1_route = route
	return true

func is_lv1_route_locked() -> bool:
	return lv1_route == "main" or lv1_route == "hidden"

## 「质心」商店唯一南门的回程目标，严格绑定已锁定的 lv1_route，杜绝串线。
func lv1_shop_return_target() -> Dictionary:
	if lv1_route == "hidden":
		return {"map": "lv1_h_corr", "spawn": "from_shop"}
	return {"map": "lv1_hub_shop", "spawn": "from_shop"}

# ------------------------------------------------ 槽位

func slot_path(slot: int) -> String:
	return "%s/slot_%d.cfg" % [SAVE_DIR, slot]

func ensure_dir() -> void:
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)

## slot < 0 表示"任意一个槽位有存档就算有"。
func has_save(slot: int = -1) -> bool:
	if slot >= 0:
		return FileAccess.file_exists(slot_path(slot))
	for i in range(SLOT_COUNT):
		if FileAccess.file_exists(slot_path(i)):
			return true
	return false

## 给「存档选择」界面用的摘要。不存在时 exists = false。
func slot_summary(slot: int) -> Dictionary:
	var info := {"slot": slot, "exists": false, "map": "", "understood": 0, "items": 0, "saved_at": ""}
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return info
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return info
	var d: Dictionary = cfg.get_value("progress", "data", {})
	info["exists"] = true
	info["map"] = String(d.get("last_map", ""))
	info["understood"] = (d.get("understood", {}) as Dictionary).size()
	var inv := Inventory.new()
	inv.apply_dict(d.get("inventory", {}))
	info["items"] = inv.total_count()
	info["saved_at"] = String(cfg.get_value("meta", "saved_at", ""))
	return info

func slot_summaries() -> Array:
	var out: Array = []
	for i in range(SLOT_COUNT):
		out.append(slot_summary(i))
	return out

func save_game(slot: int = 0) -> bool:
	ensure_dir()
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "data", to_dict())
	cfg.set_value("meta", "saved_at", Time.get_datetime_string_from_system(false, true))
	cfg.set_value("meta", "version", 1)
	var err := cfg.save(slot_path(slot))
	if err != OK:
		push_error("Progress.save_game 失败: %d" % err)
		return false
	current_slot = slot
	return true

func load_game(slot: int = 0) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(slot_path(slot)) != OK:
		return false
	apply_dict(cfg.get_value("progress", "data", {}))
	current_slot = slot
	return true

func delete_save(slot: int) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK

## 走到存档点时调用：写当前槽位；还没有槽位就写 0 号。
func save_here() -> bool:
	return save_game(current_slot if current_slot >= 0 else 0)
