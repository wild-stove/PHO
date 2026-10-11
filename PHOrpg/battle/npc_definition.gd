@tool
class_name NPCDefinition
extends Resource
## 一个战斗单位的全部数据。第0关 13 个单位 = 13 个 .tres（M5 按 Lv2-0 汇总表填）。
##
## 血量按 Lv2-0 的口径记：「1 次暴算击杀」= max_hp 1.0 + attack_damage 1.0。

enum Kind { TUTORIAL, MINI_BOSS, BOSS, BRANCH, RANDOM }

@export var id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.TUTORIAL

@export_group("弹幕")
## 一套或多套弹幕样式。每套自带的 phase_index 决定它在哪个阶段生效（-1 = 全阶段）。
## 空 = 用战斗场景里那个 Emitter 节点（老做法）。
## **每套样式会独占一个 GlyphField** —— 运动栈是按场配置的，多套共用一个场会互相覆盖。
@export var patterns: Array[BulletPattern] = []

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
## 战斗胜利后加入函数库的名字（掉落函数碎片）。空 = 不掉落。
## 击败或理解后解锁的物品 id。
## **空 = 按单位 id 取** —— 约定「这个单位的函数就是它自己」（lim -> lim、矩阵方块 -> matrix）。
## 单位 id 在物品表里查不到时视为不掉东西（教学单位 ∫面 / ∂面 / Σ 就是这种）。
@export var unlock_item: String = ""
## 击败或理解后掉落的碎片 / 货币 id（**函数不走掉落**，那是 unlock_item 的事）。
@export var drop_table: Array[String] = []
## 掉落概率（0~1），**参数挂在小怪类型上**（需求）。
## drop_table 里**每个条目各掷一次**，所以两件碎片可能只掉一件。
## 暂定 1.0 = 必掉；以后按小怪类型分别调。
@export_range(0.0, 1.0) var drop_chance: float = 1.0
## **暴算击杀**是否也算「已理解」。默认 false —— 「理解」才叫理解。
## 某些单位如果希望两条路都能解锁后续内容，在 .tres 里把它打开。
@export var understood_on_defeat: bool = false
@export var special_script: GDScript

## 这个单位解锁哪件物品。查不到定义就返回空串（等于不掉东西）。
func unlocked_item_id() -> String:
	var want := unlock_item if unlock_item != "" else id
	return want if ItemLibrary.has_item(want) else ""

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
