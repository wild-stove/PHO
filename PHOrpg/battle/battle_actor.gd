class_name BattleActor
extends RefCounted
## 一个战斗单位在**战斗内**的全部可变状态：血量、理解进度、寻思次数、阶段。
##
## 它不认识渲染、不认识弹幕、不认识菜单 —— 只提供数值与判定。

signal damaged(amount: float, remaining: float)
signal defeated()
signal phase_changed(index: int)

var definition: NPCDefinition
var hp: float = 1.0
var understanding: float = 0.0
var ponder_count: int = 0
var attack_count: int = 0
var phase_index: int = 0
var spared: bool = false
var last_reply: String = ""

func _init(def: NPCDefinition = null) -> void:
	definition = def
	reset()

func max_hp() -> float:
	return definition.max_hp if definition != null else 1.0

func hp_ratio() -> float:
	var m := max_hp()
	return clampf(hp / m, 0.0, 1.0) if m > 0.0 else 0.0

func is_defeated() -> bool:
	return hp <= 0.0

func is_resolved() -> bool:
	return is_defeated() or spared

# ---------------------------------------------------------------- 行动

## 暴算：直伤。multiplier 来自时序小游戏的准确度（0..1）；bonus 来自余项碎片等一次性加成。
func attack(multiplier: float = 1.0, bonus: float = 0.0) -> float:
	if definition == null or is_defeated():
		return 0.0
	attack_count += 1
	var dmg := (definition.attack_damage + maxf(bonus, 0.0)) * clampf(multiplier, 0.0, 2.0)
	hp = maxf(hp - dmg, 0.0)
	damaged.emit(dmg, hp)
	if hp <= 0.0:
		defeated.emit()
	refresh_phase()
	return dmg

## 寻思：累积理解进度，返回这是第几次。
func ponder() -> int:
	if definition == null:
		return 0
	ponder_count += 1
	understanding = clampf(understanding + definition.ponder_step, 0.0, 1.0)
	refresh_phase()
	return ponder_count

func can_ponder(understood: Array) -> bool:
	if definition == null or definition.understand_rule == null:
		return true
	if definition.understand_rule.min_understanding > 1.01:
		return false
	return definition.understand_rule.prerequisites_met(hp_ratio(), understood)

func can_understand(understood: Array) -> bool:
	if definition == null or definition.understand_rule == null:
		return false
	return definition.understand_rule.is_satisfied(understanding, hp_ratio(), understood)

# ---------------------------------------------------------------- 台词与阶段

func line_or(lines: Array, index: int) -> String:
	if lines.is_empty():
		return ""
	return lines[clampi(index, 0, lines.size() - 1)]

func intro_line() -> String:
	return line_or(definition.intro_lines, 0)

func ponder_line() -> String:
	if definition == null:
		return ""
	return line_or(definition.ponder_lines, maxi(ponder_count - 1, 0))

func outro_line() -> String:
	return line_or(definition.outro_lines, 0)

func phase_line() -> String:
	if definition == null or definition.phases.is_empty():
		return ""
	var ph := definition.phases[clampi(phase_index, 0, definition.phases.size() - 1)]
	return line_or(ph.lines, 0)

func refresh_phase() -> bool:
	if definition == null or definition.phases.is_empty():
		return false
	var ratio := hp_ratio()
	var target := 0
	for i in range(definition.phases.size()):
		if definition.phases[i].is_met(ratio, understanding):
			target = i
	if target == phase_index:
		return false
	phase_index = target
	phase_changed.emit(phase_index)
	return true

func reset() -> void:
	hp = max_hp()
	understanding = 0.0
	ponder_count = 0
	attack_count = 0
	phase_index = 0
	spared = false
	understanding = 0.0
	ponder_count = 0
	attack_count = 0
	phase_index = 0
