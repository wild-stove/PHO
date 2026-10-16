class_name BattleDefinition
extends Resource
## **战斗对象** —— 一场战斗自己的数据与状态。
##
## 为什么要有它（用户口径：「状态不要放角色上，直接挂战斗对象上」）：
##   * 同一个角色可以出现在**多场**战斗里（教学、复战、支线、BOSS 再战…）；
##     「这一场打过了」必须是**每一场自己的**事实，挂在 npc_id 上会互相串。
##   * 「这个角色被理解过 / 被暴算过」是**剧情事实**（分叉要用），仍然记在角色上
##     （⟨core/progress.gd⟩ 的 understood / defeated，键是 npc_id）。两者刻意分开：
##       - 状态：挂战斗对象（Progress.battles_done，键是 BattleDefinition.id）
##       - 事实：挂角色（Progress.understood / defeated，键是 npc_id）
##
## 扩展点：以后要加的东西都往这里加（弹幕谱、场地、奖励、音乐、前置条件…），
## 加字段不用动触发区、不用动战斗层。

## 状态键：这场战斗的唯一标识（存档里记的就是它）。
@export var id: String = ""
@export var display_name: String = ""
## 打的是谁 —— hp / 弹幕 / 台词 / 理解规则都在角色定义里。
@export var npc: NPCDefinition
## 行动碎片的落点（原来挂在触发区上，属于"这一场"的配置）。
@export var fragment_positions: Array[Vector2] = []
## 给剧情 / 分叉查询用（如 "teaching"、"side"、"boss"）。
@export var tags: Array[String] = []

func resolved_key() -> String:
	return id if id != "" else (npc.id if npc != null else "")
