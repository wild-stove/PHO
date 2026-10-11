class_name NPCDefinition
extends Resource
## 一个战斗单位的全部数据。第0关 13 个单位 = 13 个 .tres（M5 按 Lv2-0 汇总表填）。
##
## 血量按 Lv2-0 的口径记：「1 次暴算击杀」= max_hp 1.0 + attack_damage 1.0。

enum Kind { TUTORIAL, MINI_BOSS, BOSS, BRANCH, RANDOM }

@export var id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.TUTORIAL

@export_group("数值")
@export var max_hp: float = 1.0
@export var attack_damage: float = 1.0
@export var ponder_step: float = 0.2

@export_group("暴算时序")
## 需要按时序按下的键（InputMap 动作名）。空 = 不做小游戏，直接给满额伤害。
@export var attack_sequence: Array[String] = []
## 每一拍的间隔（秒）
@export var attack_beat: float = 0.75
## 命中容差（秒）：偏离理想时刻多少秒内还算准。越大越容易
@export var attack_window: float = 0.24

@export_group("寻思对话")
## 每次寻思弹出的选项（**占位**，Lv.3 再写具体对话内容）
@export var ponder_options: Array[String] = []
## 哪一个选项算「理解」
@export var ponder_correct: int = 0

@export_group("台词")
@export var intro_lines: Array[String] = []
@export var ponder_lines: Array[String] = []
@export var outro_lines: Array[String] = []

@export_group("机制")
@export var understand_rule: UnderstandingRule
@export var phases: Array[BattlePhase] = []
@export var required_understood: Array[String] = []
@export var drop_table: Array[String] = []
@export var special_script: GDScript

func times_to_defeat() -> int:
	return int(ceil(max_hp / maxf(attack_damage, 0.001)))

func ponders_needed() -> int:
	if understand_rule == null:
		return 0
	return int(ceil(understand_rule.min_understanding / maxf(ponder_step, 0.001)))

func requirements_met(understood: Array) -> bool:
	for npc_id in required_understood:
		if not understood.has(npc_id):
			return false
	return true

func attack_steps() -> int:
	return attack_sequence.size()
