class_name BattleSession
extends RefCounted
## 一场战斗的全部状态与规则：血量、理解、行动碎片、四个行动、弹幕定格。
##
## 它不认识渲染、不认识 UI、不认识发射器 —— 只回答「谁掉血、什么时候能理解、菜单开没开」。
##
## 四个行动现在都是**多层窗口**：选完不是直接出结果，而是进入下一层，由那一层决定结果。
##   - 暴算：时序小游戏 -> 准确度 -> 伤害
##   - 寻思：对话选项 -> 选对才推进理解
##   - 回忆：物品列表 -> 使用碎片（装备提示去穿脱）
##   - 理解：直接退出战斗

signal fragment_picked(fragment: ActionFragment)
signal menu_opened()
signal menu_closed()
signal frozen_changed(frozen: bool)
signal player_damaged(amount: float, remaining: float)
signal player_defeated()
signal battle_ended(reason: int)

enum Reason { ENEMY_DEFEATED, UNDERSTOOD, PLAYER_DEFEATED }
enum Action { NONE, ATTACK, PONDER, RECALL, UNDERSTAND }

var enemy: BattleActor
var fragments: Array = []
## 背包。**物品就是物品** —— 函数与碎片都在里面，靠 ⟨ItemDefinition.kind⟩ 区分用法。
## 为 null 时按空背包处理（不注入也能跑）。
var inventory: Object = null

## 背包里所有物品的 id（回忆页列的就是它）。
func bag_ids() -> Array:
	return inventory.ids() if inventory != null else []
var understood: Array = []

## 玩家血量的**真源**。null = 自己存一份（单元测试用，不碰 autoload）；
## 战斗层会把它设成 Progress —— 于是血量全局化、入档、跨战斗延续。
var player_state: Object = null
## 临时效果源。null 时自动从 player_state.get("effects") 读取（游戏里即 Progress.effects）。
var effects: Object = null

func _effects() -> Object:
	if effects != null:
		return effects
	if player_state != null:
		return player_state.get("effects")
	return null

var _own_max_hp: float = 5.0
var _own_hp: float = 5.0

## 血量**不在这场战斗里重置** —— 它属于全局进度，战斗只是借用。
var player_max_hp: float:
	get:
		if player_state != null:
			return float(player_state.get("player_max_hp"))
		return _own_max_hp
	set(v):
		if player_state != null:
			player_state.set("player_max_hp", v)
		else:
			_own_max_hp = v

var player_hp: float:
	get:
		if player_state != null:
			return float(player_state.get("player_hp"))
		return _own_hp
	set(v):
		if player_state != null:
			player_state.set("player_hp", v)
		else:
			_own_hp = v

## 无敌帧时长：防止一帧内被十发弹幕秒杀
var invuln_time: float = 0.8

var running: bool = false
var frozen: bool = false
var active_fragment: ActionFragment = null
var end_reason: int = -1

## 受弹幕伤害的倍率。1.0 = 不减。由战斗层按「已装备」每帧现算写进来。
var damage_scale: float = 1.0

var _invuln: float = 0.0

func _init(definition: NPCDefinition = null, fragment_positions: Array = []) -> void:
	enemy = BattleActor.new(definition)
	spawn_fragments(fragment_positions)

# ---------------------------------------------------------------- 生命周期

func start() -> void:
	running = true
	frozen = false
	active_fragment = null
	end_reason = -1
	_invuln = 0.0
	# 刻意**不重置玩家血量** —— 它是全局的，见 player_state
	if enemy != null:
		enemy.reset()

func finish(reason: int) -> void:
	if not running:
		return
	running = false
	end_reason = reason
	if frozen:
		_set_frozen(false)
	battle_ended.emit(reason)

func is_over() -> bool:
	return not running

# ---------------------------------------------------------------- 行动碎片与定格

func spawn_fragments(positions: Array, ch: String = "#") -> void:
	fragments.clear()
	for i in range(positions.size()):
		var pos: Vector2 = positions[i]
		var f := ActionFragment.new(i, pos, ch)
		# 初始这批也要会动 —— 否则「碎片会移动」只体现在后来补的那些上（踩过的坑）
		f.set_motion(FRAG_MODES[_rng.randi() % FRAG_MODES.size()], _rng)
		fragments.append(f)

## ---------------------------------------------------------------- 碎片：移动 + 补充
##
## 用户指出的核心问题：碎片/弹幕/玩家三者彼此无关。这一版先让碎片**会动**、
## 并且**会补充**（不再是静止的有限个）。具体玩法后面再打磨。
const FRAG_TARGET := 4          ## 场上维持几个
const FRAG_EVERY := 1.6         ## 补一个的间隔（秒）
const FRAG_MODES := [ActionFragment.Mode.ORBIT, ActionFragment.Mode.DRIFT, ActionFragment.Mode.ORBIT]

var _frag_t: float = 0.0
var _rng := RandomNumberGenerator.new()
## true 时由外部（BattleLayer + NpcVisual）按 BOSS 弹幕与阶段发射碎片，跳过默认随机角落刷点
var managed_fragments: bool = false
## true 时启用结构化占位台词与选项（完成结构前统一显示「还要 N 次寻思」与「第 n 次寻思正确/错误选项」）
var structured_ponder_ui: bool = false

func add_fragment(f: ActionFragment) -> void:
	if f != null:
		fragments.append(f)

## 每帧推进碎片：
##   1. 拿走已拾取或超时的碎片（从数组里移除，视图自然不再画它）
##   2. 推进每个碎片的运动（传入 player_pos 供 lim 芝诺退缩等机制使用）
##   3. 非托管模式下才走兜底随机补充
func advance_fragments(delta: float, arena: Rect2, player_pos: Vector2 = Vector2.ZERO) -> void:
	if not running:
		return
	var keep: Array = []
	for f in fragments:
		if f.taken or f.is_expired():
			continue
		f.advance(delta, arena, player_pos)
		if not f.is_expired():
			keep.append(f)
	fragments = keep
	if managed_fragments:
		return
	_frag_t += delta
	if fragments.size() >= FRAG_TARGET or _frag_t < FRAG_EVERY:
		return
	_frag_t = 0.0
	_spawn_one(arena, player_pos)

func _spawn_one(arena: Rect2, player_pos: Vector2) -> void:
	var m := 30.0
	var best := Vector2.ZERO
	# 试几次找一个离玩家不太近的点（太近会一出生就被踩掉）
	for i in range(12):
		best = Vector2(
			_rng.randf_range(arena.position.x + m, arena.end.x - m),
			_rng.randf_range(arena.position.y + m, arena.end.y - m))
		if player_pos == Vector2.ZERO or best.distance_to(player_pos) > 80.0:
			break
	var f := ActionFragment.new(fragments.size(), best, "#")
	f.set_motion(FRAG_MODES[_rng.randi() % FRAG_MODES.size()], _rng)
	fragments.append(f)

func remaining_fragments() -> int:
	var n := 0
	for f in fragments:
		if not f.taken:
			n += 1
	return n

## 玩家站到碎片上就拾取（碎片被**消耗**）-> 弹幕定格 + 菜单弹出。
func try_pick(player_pos: Vector2) -> bool:
	if not running or frozen:
		return false
	for f in fragments:
		if not f.contains(player_pos):
			continue
		f.take()
		active_fragment = f
		_set_frozen(true)
		fragment_picked.emit(f)
		menu_opened.emit()
		return true
	return false

func close_menu() -> void:
	if not frozen:
		return
	active_fragment = null
	_set_frozen(false)
	menu_closed.emit()

func _set_frozen(v: bool) -> void:
	if frozen == v:
		return
	frozen = v
	frozen_changed.emit(frozen)

# ---------------------------------------------------------------- 数据查询（给菜单用）

func definition() -> NPCDefinition:
	return enemy.definition if enemy != null else null

func attack_sequence() -> Array:
	var d := definition()
	return d.attack_sequence if d != null else []

func attack_beat() -> float:
	var d := definition()
	return maxf(d.attack_beat, 0.05) if d != null else 0.75

func attack_window() -> float:
	var d := definition()
	return maxf(d.attack_window, 0.01) if d != null else 0.24

func ponder_options() -> Array:
	var d := definition()
	if d == null:
		return []
	if structured_ponder_ui:
		var n := (enemy.ponder_count + 1) if enemy != null else 1
		var ci := ponder_correct()
		if ci == 0:
			return ["第%d次寻思正确选项" % n, "第%d次寻思错误选项" % n]
		return ["第%d次寻思错误选项" % n, "第%d次寻思正确选项" % n]
	return d.ponder_options

func ponder_correct() -> int:
	var d := definition()
	if d == null:
		return -1
	if structured_ponder_ui:
		return 0 if d.ponder_correct == 0 else 1
	return d.ponder_correct

func can_understand() -> bool:
	if enemy == null or not running:
		return false
	return enemy.can_understand(understood)

# ---------------------------------------------------------------- 四个行动

## 执行一个行动。payload 由多层窗口的**最后一层**填：
##   ATTACK  -> {"accuracy": 0..1}
##   PONDER  -> {"choice": int}
##   RECALL  -> {"function": String}
## 返回值是给 UI 用的摘要。
func perform(action: int, payload: Dictionary = {}) -> Dictionary:
	var out := {"action": action, "line": "", "damage": 0.0, "ended": false, "reason": -1}
	if not running or enemy == null:
		return out

	match action:
		Action.ATTACK:
			var acc: float = clampf(float(payload.get("accuracy", 1.0)), 0.0, 1.0)
			var fx := _effects()
			var bonus: float = float(fx.call("take_attack_bonus")) if fx != null and fx.has_method("take_attack_bonus") else 0.0
			out["accuracy"] = acc
			out["bonus"] = bonus
			out["damage"] = enemy.attack(acc, bonus)
			if enemy.is_defeated():
				out["line"] = enemy.outro_line()
		Action.PONDER:
			var choice := int(payload.get("choice", -1))
			var correct := choice == ponder_correct()
			out["choice"] = choice
			out["correct"] = correct
			if correct:
				enemy.ponder()
			out["line"] = enemy_line() if structured_ponder_ui else enemy.ponder_line()
		Action.RECALL:
			var item_id := String(payload.get("item", ""))
			out["item"] = item_id
			var res := _use_recall_item(item_id)
			out["used"] = bool(res["used"])
			out["line"] = String(res["line"])
		Action.UNDERSTAND:
			if can_understand():
				out["line"] = enemy.outro_line()
				finish(Reason.UNDERSTOOD)
				out["ended"] = true
				out["reason"] = Reason.UNDERSTOOD
		_:
			pass

	if running and enemy.is_defeated():
		finish(Reason.ENEMY_DEFEATED)
		out["ended"] = true
		out["reason"] = Reason.ENEMY_DEFEATED

	close_menu()
	return out

func _use_recall_item(item_id: String) -> Dictionary:
	if item_id == "":
		return {"used": false, "line": recall_text()}
	var nm := ItemLibrary.display_name_of(item_id)
	var def := ItemLibrary.get_item(item_id)
	if def == null:
		return {"used": false, "line": "没有「%s」" % nm}
	if def.is_equipment():
		return {"used": false, "line": "%s 是装备，穿上才生效" % nm}
	if inventory == null or not inventory.has(item_id):
		return {"used": false, "line": "背包里没有 %s" % nm}
	var fx := _effects()
	if fx == null or not fx.has_method("apply"):
		return {"used": false, "line": "（没有效果系统）"}
	var target: Object = player_state if player_state != null else self
	var what: String = String(fx.call("apply", int(def.effect), float(def.amount), float(def.duration), target))
	inventory.remove(item_id)
	return {"used": true, "line": "%s：%s" % [nm, what]}

func recall_line(item_id: String) -> String:
	if item_id == "":
		return recall_text()
	var nm := ItemLibrary.display_name_of(item_id)
	var def := ItemLibrary.get_item(item_id)
	if def != null and def.is_equipment():
		return "%s 是装备，穿上才生效" % nm
	return "回忆：%s" % nm

func recall_text() -> String:
	var bag := bag_ids()
	if bag.is_empty():
		return "（背包是空的）"
	var names: Array = []
	for id in bag:
		names.append(ItemLibrary.display_name_of(String(id)))
	return "回忆：" + "、".join(names)

# ---------------------------------------------------------------- 伤害

func tick(delta: float) -> void:
	if _invuln > 0.0:
		_invuln = maxf(_invuln - delta, 0.0)

func is_invulnerable() -> bool:
	return _invuln > 0.0

func apply_damage(amount: float) -> float:
	if not running or amount <= 0.0:
		return 0.0
	if _invuln > 0.0:
		return 0.0
	player_hp = maxf(player_hp - amount, 0.0)
	_invuln = invuln_time
	player_damaged.emit(amount, player_hp)
	if player_hp <= 0.0:
		player_defeated.emit()
		finish(Reason.PLAYER_DEFEATED)
	return amount

## 用玩家 AABB 撞弹幕。命中的弹幕被消耗。无敌帧期间不结算也不消耗。
func hit_test(player_pos: Vector2, half_extent: Vector2, particles: Array) -> float:
	if not running or frozen or is_invulnerable():
		return 0.0
	var box := Rect2(player_pos - half_extent, half_extent * 2.0)
	var total := 0.0
	for p in particles:
		if not p.is_bullet or not p.alive or not p.is_born():
			continue
		var r: float = maxf(p.hit_radius, 0.0)
		if not box.intersects(Rect2(p.pos - Vector2(r, r), Vector2(r, r) * 2.0)):
			continue
		total += p.damage
		p.alive = false
	if total > 0.0:
		# 装备减伤在这里统一生效 —— 命中结算是**唯一**的伤害入口，
		# 所以减伤只需要守这一处（矩阵方块常驻 + ε-δ 低血量叠加）
		total *= damage_scale
		apply_damage(total)
	return total

# ---------------------------------------------------------------- 给 UI 的数据

func status_rows() -> Array:
	var rows: Array = []
	rows.append({"name": "你", "ratio": player_hp / maxf(player_max_hp, 0.001), "is_player": true})
	if enemy != null and enemy.definition != null:
		rows.append({"name": enemy.definition.display_name, "ratio": enemy.hp_ratio(), "is_player": false})
	return rows

func enemy_line() -> String:
	if enemy == null:
		return ""
	if structured_ponder_ui:
		return _structured_enemy_line()
	if enemy.is_defeated():
		return enemy.outro_line()
	if enemy.ponder_count > 0:
		return enemy.ponder_line()
	return enemy.intro_line()

func _structured_enemy_line() -> String:
	var d := definition()
	if d == null:
		return ""
	if enemy.is_defeated():
		return "已击败"
	if can_understand():
		return "已可理解"
	var needed := d.ponders_needed()
	var remain := maxi(needed - enemy.ponder_count, 0)
	var missing: Array[String] = []
	if d.understand_rule != null:
		for req in d.understand_rule.required_understood:
			if not understood.has(req):
				missing.append(String(req))
	if remain > 0:
		if missing.is_empty():
			return "还要 %d 次寻思" % remain
		return "还要 %d 次寻思（还需先理解：%s）" % [remain, "、".join(missing)]
	if not missing.is_empty():
		return "还要 0 次寻思（但还需先理解：%s）" % "、".join(missing)
	if d.understand_rule != null and enemy.hp_ratio() > d.understand_rule.max_hp_ratio:
		return "还要 0 次寻思（还需先压低血量）"
	return "已可理解"
