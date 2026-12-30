class_name PlayerEffects
extends RefCounted
## 用碎片换来的**临时状态**。
##
## **刻意不进存档** —— 缓冲是「这一趟」的东西。读档回到半血却带着几分钟前的加速，反而怪。
## 装备的持续效果也不在这里：那些直接查「已装备」（⟨Inventory.equipped⟩）。

## 分次回血（级数碎片）：
##   - 战斗外 (in_battle == false)：每隔 heal_interval 秒自动结算 1 次
##   - 战斗内 (in_battle == true) ：改为按回合结算，每执行一次战斗行动结算 1 次（使用当回合立即结算第 1 次）
##   - 战后未用完的次数自动无缝衔接回战斗外定时结算，不浪费任何回血
var heal_per_tick: float = 0.0
var heal_ticks_left: int = 0
var heal_interval: float = 1.0
var _heal_timer: float = 0.0
var in_battle: bool = false

## 限时加速（微分碎片），存的是**倍率增量**（0.5 = +50%）
var speed_bonus: float = 0.0
var speed_time_left: float = 0.0

## ▽ 的「贴危险加速」：越靠近伤害源越快。由战斗层每帧写进来，不在这里自己算。
var proximity_haste: float = 0.0

## 下一次暴算的伤害加成（余项碎片）
var next_attack_bonus: float = 0.0

## 下一次回忆使用的碎片效果翻倍（连乘碎片）
var next_recall_double: bool = false

func is_idle() -> bool:
	return heal_ticks_left <= 0 and speed_time_left <= 0.0 \
		and is_zero_approx(proximity_haste) and is_zero_approx(next_attack_bonus) \
		and not next_recall_double

func speed_multiplier() -> float:
	return clampf(1.0 + speed_bonus + proximity_haste, 0.1, 4.0)

# ---------------------------------------------------------------- 用一件碎片

## 施加一个效果。返回一句给人看的说明。
## **连乘在这里生效**：它把「这一次」的效果翻倍，然后自己清掉。
func apply(effect: int, amount: float, duration: float, target: Object) -> String:
	var mul := 2.5 if next_recall_double else 1.0
	next_recall_double = false
	match effect:
		ItemDefinition.Effect.HEAL_OVER_TIME:
			var ticks := maxi(int(round(duration)), 1)
			heal_ticks_left += ticks
			heal_per_tick += amount * mul
			_heal_timer = 0.0
			var mode_str := "回合" if in_battle else "次"
			return "分 %d %s共回复 %.0f 点" % [ticks, mode_str, amount * mul * float(ticks)]
		ItemDefinition.Effect.SPEED_UP:
			speed_time_left = maxf(speed_time_left, duration)
			speed_bonus += amount * mul
			return "移速 +%d%%（%.0f 秒）" % [int(round(amount * mul * 100.0)), duration]
		ItemDefinition.Effect.NEXT_ATTACK_UP:
			next_attack_bonus += amount * mul
			return "下一次暴算 +%d" % int(round(amount * mul))
		ItemDefinition.Effect.NEXT_RECALL_DOUBLE:
			next_recall_double = true
			return "下一次回忆里用的碎片效果提升至 2.5 倍"
		_:
			return "这件物品的效果还没实现"

# ---------------------------------------------------------------- 每帧

func tick(delta: float, target: Object) -> void:
	if speed_time_left > 0.0:
		speed_time_left = maxf(speed_time_left - delta, 0.0)
		if speed_time_left <= 0.0:
			speed_bonus = 0.0
	if heal_ticks_left > 0 and not in_battle:
		_heal_timer += delta
		while _heal_timer >= heal_interval and heal_ticks_left > 0:
			_heal_timer -= heal_interval
			_consume_heal_tick(target)

## 战斗内每完成一次行动结算 1 回合回血。返回本次实际回复量。
func tick_battle_turn(target: Object) -> float:
	if heal_ticks_left <= 0:
		return 0.0
	return _consume_heal_tick(target)

func _consume_heal_tick(target: Object) -> float:
	if heal_ticks_left <= 0:
		return 0.0
	var amt := heal_per_tick
	heal_ticks_left -= 1
	if target != null and target.has_method("heal"):
		target.call("heal", amt)
	if heal_ticks_left <= 0:
		heal_per_tick = 0.0
		_heal_timer = 0.0
	return amt

# ---------------------------------------------------------------- 一次性取用

## 取走「下一次暴算」的加成（取完清零 —— 它就是一次性的）。
func take_attack_bonus() -> float:
	var v := next_attack_bonus
	next_attack_bonus = 0.0
	return v

## 只查看，不取走。
func peek_attack_bonus() -> float:
	return next_attack_bonus

func clear() -> void:
	heal_per_tick = 0.0
	heal_ticks_left = 0
	_heal_timer = 0.0
	speed_bonus = 0.0
	speed_time_left = 0.0
	proximity_haste = 0.0
	next_attack_bonus = 0.0
	next_recall_double = false

## 给面板 / 控制台显示的一行行状态。
func lines() -> Array:
	var out: Array = []
	if heal_ticks_left > 0:
		var unit := "回合" if in_battle else "次"
		out.append("回复中：还剩 %d %s（每次 %.1f）" % [heal_ticks_left, unit, heal_per_tick])
	if speed_time_left > 0.0:
		out.append("加速中：+%d%%，剩 %.1f 秒" % [int(round(speed_bonus * 100.0)), speed_time_left])
	if proximity_haste > 0.0:
		out.append("▽：+%d%%" % int(round(proximity_haste * 100.0)))
	if next_attack_bonus > 0.0:
		out.append("下一次暴算 +%d" % int(round(next_attack_bonus)))
	if next_recall_double:
		out.append("下一次回忆的碎片效果翻倍")
	return out
