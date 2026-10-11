class_name BattlePhase
extends Resource
## 一个战斗阶段：触发条件 + 该阶段的台词 + 表现钩子。
##
## 第0关的 ∫/∂ 融合体三阶段就是三个 BattlePhase：
##   阶段1（∂ 主导）-> 阶段2（∫ 主导）-> 阶段3（融合终极）
## 判定用血量阈值（可叠加理解进度门槛）。

@export var phase_id: String = ""
## 血量百分比 <= 这个值就满足进入条件（1.0 = 开局即满足）
@export_range(0.0, 1.0) var hp_below: float = 1.0
@export_range(0.0, 1.0) var min_understanding: float = 0.0
@export var lines: Array[String] = []
@export var special_script: GDScript

func is_met(hp_ratio: float, u: float) -> bool:
	return hp_ratio <= hp_below and u >= min_understanding
