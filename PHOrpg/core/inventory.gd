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

const EQUIP_SLOTS := 3

## item_id -> 数量
var items: Dictionary = {}
## 已装备的 item_id（装备类的子集，最多 EQUIP_SLOTS 个）
var equipped: Array = []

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

func has_free_slot() -> bool:
	return equipped.size() < EQUIP_SLOTS

func is_equipped(id: String) -> bool:
	return equipped.has(id)

## 穿上。槽满时返回 false —— 由调用方决定替换谁（换装备这个动作才有意义）。
func equip(id: String) -> bool:
	if is_equipped(id):
		return true
	if not has(id) or not has_free_slot():
		return false
	equipped.append(id)
	return true

## 替换：槽满时挤掉 replace_id。replace_id 不在身上就退化成普通穿上。
func equip_replacing(id: String, replace_id: String) -> bool:
	if is_equipped(id):
		return true
	if not has(id):
		return false
	var at := equipped.find(replace_id)
	if at < 0:
		return equip(id)
	equipped[at] = id
	return true

func unequip(id: String) -> bool:
	var at := equipped.find(id)
	if at < 0:
		return false
	equipped.remove_at(at)
	return true

# ---------------------------------------------------------------- 入档

func to_dict() -> Dictionary:
	return {"items": items.duplicate(true), "equipped": equipped.duplicate()}

func apply_dict(d: Dictionary) -> void:
	items = (d.get("items", {}) as Dictionary).duplicate(true)
	equipped = (d.get("equipped", []) as Array).duplicate()
	# 装备列表不能指向已经没有的东西，也不能超过槽位
	for i in range(equipped.size() - 1, -1, -1):
		if not has(String(equipped[i])):
			equipped.remove_at(i)
	while equipped.size() > EQUIP_SLOTS:
		equipped.pop_back()

func clear() -> void:
	items.clear()
	equipped.clear()
