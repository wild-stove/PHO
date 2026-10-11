class_name Inventory
extends RefCounted
## 背包。**函数和碎片都装在这里，都是物品**，区别只看 ⟨ItemDefinition.kind⟩。
##
## 刻意**不依赖 Progress 的理解 / 击败记录**：
##   - ⟨Progress.understood / defeated / resolution_log⟩ 记的是「发生过什么」—— 分叉要用
##   - 背包记的是「玩家手里有什么」—— 用不用、穿不穿
## 两件事分开存，改一边不会牵动另一边。
##
## 放 Progress 里只是因为它要入档，不是因为它属于「进度」。

## 装备**容量**。全局、可更改、进存档 —— 装备不看「几个槽位」，看「占多少容量」。
## 每件装备占多少**挂在物品自己身上**（⟨ItemDefinition.capacity_cost⟩）。
const DEFAULT_CAPACITY := 3
## 查不到定义的装备按这个算 —— 不认识的装备不能白穿。
const DEFAULT_COST := 1

## item_id -> 数量
var items: Dictionary = {}
## 已装备的 item_id（装备类的子集）。**不限制个数，限制的是容量总和。**
var equipped: Array = []
## 装备容量上限。可以随剧情 / 道具 / 调试改动，跟着存档走。
var equip_capacity: int = DEFAULT_CAPACITY

# ---------------------------------------------------------------- 查询

func ids() -> Array:
	var out: Array = items.keys()
	out.sort()
	return out

func count_of(id: String) -> int:
	return int(items.get(id, 0))

func has(id: String, n: int = 1) -> bool:
	return count_of(id) >= n

func is_empty() -> bool:
	return items.is_empty()

func total_count() -> int:
	var n := 0
	for id in items:
		n += int(items[id])
	return n

# ---------------------------------------------------------------- 增删

func add(id: String, n: int = 1) -> int:
	if id == "" or n <= 0:
		return count_of(id)
	items[id] = count_of(id) + n
	return int(items[id])

func remove(id: String, n: int = 1) -> bool:
	if n <= 0 or count_of(id) < n:
		return false
	var left := count_of(id) - n
	if left <= 0:
		items.erase(id)
		unequip(id)
	else:
		items[id] = left
	return true

# ---------------------------------------------------------------- 装备

func equipped_count() -> int:
	return equipped.size()

## 一件装备占多少容量。**问物品** —— 查不到定义就按 DEFAULT_COST。
static func cost_of(item_id: String) -> int:
	var d := ItemLibrary.get_item(item_id)
	if d == null:
		return DEFAULT_COST
	return maxi(int(d.capacity_cost), 0)

func used_capacity() -> int:
	var n := 0
	for id in equipped:
		n += cost_of(String(id))
	return n

func remaining_capacity() -> int:
	return maxi(equip_capacity - used_capacity(), 0)

func is_equipped(id: String) -> bool:
	return equipped.has(id)

## 还装得下吗。**已经穿着的返回 true**（幂等）。
func can_equip(id: String) -> bool:
	if is_equipped(id):
		return true
	if not has(id):
		return false
	return used_capacity() + cost_of(id) <= equip_capacity

## 穿上。容量不够返回 false —— 由调用方决定换下谁（换装备这个动作才有意义）。
func equip(id: String) -> bool:
	if is_equipped(id):
		return true
	if not can_equip(id):
		return false
	equipped.append(id)
	return true

## 替换：把 replace_id 换下来再装 id，腾出来的容量给新的用。
## 仍然装不下就**整个还原** —— 不留「已经卸了旧的、新的又没装上」的半截状态。
func equip_replacing(id: String, replace_id: String) -> bool:
	if is_equipped(id):
		return true
	if not has(id):
		return false
	var at := equipped.find(replace_id)
	if at < 0:
		return equip(id)
	var old := String(equipped[at])
	equipped[at] = id
	if used_capacity() > equip_capacity:
		equipped[at] = old
		return false
	return true

## 改容量。**调小之后装不下的从后往前脱掉**，保证背包任何时候都自洽。
func set_capacity(n: int) -> void:
	equip_capacity = maxi(n, 0)
	while used_capacity() > equip_capacity and not equipped.is_empty():
		equipped.pop_back()

func unequip(id: String) -> bool:
	var at := equipped.find(id)
	if at < 0:
		return false
	equipped.remove_at(at)
	return true

# ---------------------------------------------------------------- 入档

func to_dict() -> Dictionary:
	return {
		"items": items.duplicate(true),
		"equipped": equipped.duplicate(),
		"equip_capacity": equip_capacity,
	}

func apply_dict(d: Dictionary) -> void:
	items = (d.get("items", {}) as Dictionary).duplicate(true)
	equipped = (d.get("equipped", []) as Array).duplicate()
	# 旧存档没有容量字段 -> 回到默认；容量被改小过 -> 用存档里的值
	equip_capacity = maxi(int(d.get("equip_capacity", DEFAULT_CAPACITY)), 0)
	# 装备列表不能指向已经没有的东西
	for i in range(equipped.size() - 1, -1, -1):
		if not has(String(equipped[i])):
			equipped.remove_at(i)
	# 或者已经超出容量的（旧存档 / 容量被调小）
	while used_capacity() > equip_capacity and not equipped.is_empty():
		equipped.pop_back()

func clear() -> void:
	items.clear()
	equipped.clear()
	equip_capacity = DEFAULT_CAPACITY
