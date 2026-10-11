class_name BagView
extends RefCounted
## 背包在**战斗内菜单**和**战斗外面板**里的**同一套呈现**。
##
## 两边都调这里 —— 格式就不会各写一份然后慢慢漂开。这正是「格式统一」的落实方式：
## 不是把两段代码改得一样，而是让它们本来就只有一段。
##
## **一页不超过四行**（需求）。超过就分页，且由**光标驱动**：
## 走到本页最后一行再往下就翻页，不需要额外的翻页键，也不需要「下一页」这种占行数的按钮。

const PAGE_ROWS := 4

static func ids(inv) -> Array:
	return inv.ids() if inv != null else []

static func total(inv) -> int:
	return ids(inv).size()

static func page_count(inv) -> int:
	return maxi(int(ceil(float(total(inv)) / float(PAGE_ROWS))), 1)

## 全局序号在第几页。
static func page_of(index: int) -> int:
	return maxi(index, 0) / PAGE_ROWS

## 全局序号在本页里的第几个。
static func slot_of(index: int) -> int:
	return maxi(index, 0) % PAGE_ROWS

## 某一页的「背包行」。**行自带 action** —— 两个界面都只负责画和调度，不认识具体物品。
static func rows(inv, page: int) -> Array:
	var all := ids(inv)
	var p := clampi(page, 0, page_count(inv) - 1)
	var out: Array = []
	for i in range(p * PAGE_ROWS, mini((p + 1) * PAGE_ROWS, all.size())):
		out.append(row_for(inv, String(all[i])))
	return out

static func row_for(inv, id: String) -> Dictionary:
	return {
		"label": ItemLibrary.display_name_of(id),
		"value": value_for(inv, id),
		"ratio": -1.0,
		"action": action_for(inv, id),
	}

## 状态文字：已装备 / 未装备 / 可用，加上数量；装备再带上容量占用。
static func value_for(inv, id: String) -> String:
	if inv == null:
		return ""
	var n := int(inv.count_of(id))
	var def := ItemLibrary.get_item(id)
	var tag := "可用"
	if bool(inv.is_equipped(id)):
		tag = "已装备"
	elif def != null and def.is_equipment():
		tag = "未装备"
	var value := "%s  ×%d" % [tag, n]
	if def != null and def.is_equipment():
		value = "容量%d  %s" % [int(def.capacity_cost), value]
	return value

## 这一行按下回车会做什么。**动作由数据决定**，不由界面决定。
static func action_for(inv, id: String) -> Dictionary:
	if inv == null:
		return {}
	if bool(inv.is_equipped(id)):
		return {"kind": "unequip", "id": id}
	var def := ItemLibrary.get_item(id)
	if def != null and def.is_equipment():
		return {"kind": "equip", "id": id}
	return {"kind": "use", "id": id}

## 只有一页时返回空串 —— 别给玩家看「第 1 / 1 页」。
static func page_label(inv, page: int) -> String:
	var n := page_count(inv)
	if n <= 1:
		return ""
	return "第 %d / %d 页" % [page + 1, n]

## 在本页里上下移动（到头**绕回本页**，不跨页 —— 跨页是左右键的事）。
static func step_in_page(inv, index: int, delta: int) -> int:
	var page := page_of(index)
	var count := rows(inv, page).size()
	if count <= 0:
		return 0
	return page * PAGE_ROWS + posmod(slot_of(index) + delta, count)

## 翻页（左右键）。光标尽量留在同一位置，新页更短就落到它最后一行。
static func turn_page(inv, index: int, step: int) -> int:
	var pages := page_count(inv)
	if pages <= 1:
		return index
	var page := clampi(page_of(index) + step, 0, pages - 1)
	var count := rows(inv, page).size()
	if count <= 0:
		return page * PAGE_ROWS
	return page * PAGE_ROWS + clampi(slot_of(index), 0, count - 1)

## 这个方向还有没有页可翻（用来决定要不要响应左右键）。
static func can_turn(inv, index: int, step: int) -> bool:
	var pages := page_count(inv)
	if pages <= 1:
		return false
	var page := page_of(index) + step
	return page >= 0 and page < pages

## 菜单那种一行一个字符串的地方用的合并写法。
static func row_text(row: Dictionary) -> String:
	return "%s   %s" % [String(row.get("label", "")), String(row.get("value", ""))]
