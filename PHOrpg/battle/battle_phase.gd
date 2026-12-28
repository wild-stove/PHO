class_name BattlePhase
extends Resource
## 一个战斗阶段：触发条件 + 该阶段的台词 + 表现钩子。
##
## 第0关的 ∫/∂ 融合体三阶段就是三个 BattlePhase：
##   阶段1（∂ 主导）-> 阶段2（∫ 主导）-> 阶段3（融合终极）
## 判定用血量阈值（可叠加理解进度门槛）。

@export var phase_id: String = ""
## 血量百分比 <= 这个值即满足（暴算路线触发）；1.0 = 开局即满足
@export_range(0.0, 1.0) var hp_below: float = 1.0
## 理解进度 >= 这个值即满足（理解路线触发）；0.0 = 不单独按理解触发
@export_range(0.0, 1.0) var min_understanding: float = 0.0
@export var lines: Array[String] = []
@export var special_script: GDScript

func is_met(hp_ratio: float, u: float) -> bool:
	var has_hp := hp_below < 1.0
	var has_u := min_understanding > 0.0
	if has_hp and has_u:
		# 暴算（打低血量）或理解（推进寻思）任一达标即可进入该阶段
		return hp_ratio <= hp_below or u >= min_understanding
	if has_hp:
		return hp_ratio <= hp_below
	if has_u:
		return u >= min_understanding
	return true
