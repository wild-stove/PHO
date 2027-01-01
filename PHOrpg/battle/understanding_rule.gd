@tool
class_name UnderstandingRule
extends Resource
## 「理解」解锁判定：f(u, h) = True 的具体形式。
##
## **物品不能帮助理解**：函数与碎片都不参与判定（设计定稿，见 ⟨PHO/物品/0.md⟩）。
## 曾经的第三项 s（已收集函数）已删除。
##
## 刻意用**受限表达式**而不是给每个 BOSS 写一段判定代码 —— 第0关 13 个单位、
## 后面还有几十个，判定必须能被数据描述。
##
##   理解进度 u  >= min_understanding
##   血量百分比 h <= max_hp_ratio        （1.0 = 不限）
##   且已理解 required_understood 里的前置单位
##
## 真需要更怪的判定时，让 NPCDefinition 挂 special_script 覆写。

@export var min_understanding: float = 0.6
@export_range(0.0, 1.0) var max_hp_ratio: float = 1.0
@export var required_understood: Array[String] = []

func prerequisites_met(hp_ratio: float, understood: Array) -> bool:
	if hp_ratio > max_hp_ratio:
		return false
	for npc_id in required_understood:
		if not understood.has(npc_id):
			return false
	return true

func is_satisfied(u: float, hp_ratio: float, understood: Array) -> bool:
	if u < min_understanding:
		return false
	return prerequisites_met(hp_ratio, understood)

func describe() -> String:
	return "u>=%.2f h<=%.2f 已理解%s" % [min_understanding, max_hp_ratio, str(required_understood)]
