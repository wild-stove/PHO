@tool
class_name ItemDefinition
extends Resource
## 一件**物品**。
##
## **必须有 @tool**：编辑器里 ⟨load()⟩ 一个 .tres，若它挂的脚本不是 @tool，
## 拿到的就是**占位实例** —— 属性读得到、方法调不到（报 "Attempt to call a method
## on a placeholder instance"），而且 ⟨has_method()⟩ 还会骗你返回 true（坑 45 的完整机理）。
##
## 函数与碎片**不是两类东西** —— 都是背包里的物品，区别只在「使用效果」：
## 装备类穿上才生效，消耗类用完就少一个。所以这里只有一个 Kind 字段，
## 没有「函数类 / 碎片类」。

enum Kind { EQUIP, CONSUME }

## 使用效果。**机制种类固定，数值全部待平衡（⚖）**，数值走下面的 amount/duration/count。
enum Effect {
	NONE,
	# ---- 装备类（穿上才生效）----
	LIM_SLOW,           # 附近的弹幕减速
	I_AFTERIMAGE,       # 移动时留下残影
	MATRIX_REDUCE,      # 受弹幕伤害降低
	GRAD_HASTE,         # 越靠近伤害源，移速越高（v7 从「方向提示」改的）
	EPSDELTA_REDUCE,    # 低血量时进一步减伤
	CONTOUR_CLEAR,      # 击败敌人时清掉周围的弹幕
	# ---- 消耗类（使用一次消耗一个）----
	HEAL_OVER_TIME,     # 分次回血
	SPEED_UP,           # 一段时间内移速提升
	NEXT_ATTACK_UP,     # 下一次暴算伤害提升
	NEXT_RECALL_DOUBLE, # 下一次回忆中使用的碎片效果翻倍
	# ---- 武器/辅助装备类（对标 Undertale 玩具刀等隐藏装备）----
	CALC_ATTACK,        # 常驻提升暴算伤害（如 CASIO fx-991CN X）
}

@export var id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.EQUIP
@export var effect: Effect = Effect.NONE
## 这件装备**占用多少容量**（只对装备类有意义）。
## **挂在物品自己身上**，不写死在代码里 —— 平衡时改数据，不用改代码。
@export_range(0, 99) var capacity_cost: int = 1
## 效果参数（幅度 / 半径 / 次数…）。语义随 effect 变，全部 ⚖待平衡。
@export var amount: float = 0.0
## 持续时间（秒）。0 = 立即结算或常驻。
@export var duration: float = 0.0
## 作用半径（像素）。0 = 不涉及范围。
@export var radius: float = 0.0
## 触发阈值。目前给 ε-δ 用：血量比例低于它才生效。
@export_range(0.0, 1.0) var threshold: float = 0.5
@export var description: String = ""

func is_equipment() -> bool:
	return kind == Kind.EQUIP

func is_consumable() -> bool:
	return kind == Kind.CONSUME
