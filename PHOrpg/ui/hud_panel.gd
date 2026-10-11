class_name PlayerStatusPanel
extends Win95ListWindow
## 玩家面板：世界里按 Q 打开。显示状态 / 背包 / 进度。
##
## **可扩展性靠「节」**：面板自己不认识任何具体内容。
## 一节 = ⟨register_section(id, title, provider)⟩，provider 是一个返回行数组的 Callable：
##     [{label: String, value: String, ratio: float}]   ratio < 0 表示不画条
## 以后要加「装备」「结局倾向」「已理解名单」「成就」……只要注册一个 provider，
## **不用动这里的布局与绘制**。
##
## 继承 Win95ListWindow 是为了白拿「标题栏拖拽 + 输入闸门 + 夹取 + 居中」；
## 行模型本身用不上（rows() 恒为空，item_at 永远 -1）。

signal closed()

## 注意：ROW_H / PAD / TITLE_H 在父类已有，Godot 不允许遮蔽，所以这里另起名字。
const PANEL_ROW_H := 18.0
const HEAD_H := 20.0
const SEC_GAP := 8.0

## 面板数据的来源。默认走 Progress 全局；测试可以注入（编辑器的 autoload 是占位实例）。
var state_source: Object = null

var sections: Array = []

func _ps() -> Object:
	return state_source if state_source != null else Progress

func _ready() -> void:
	super()
	title = "状态"
	width = 400.0
	_register_default_sections()
	relayout()

# ---------------------------------------------------------------- 节（扩展点）

## at < 0 表示追加到末尾。
func register_section(id: String, section_title: String, provider: Callable, at: int = -1) -> void:
	unregister_section(id)
	var s := {"id": id, "title": section_title, "provider": provider}
	if at < 0 or at >= sections.size():
		sections.append(s)
	else:
		sections.insert(at, s)
	relayout()

func unregister_section(id: String) -> void:
	for i in range(sections.size() - 1, -1, -1):
		if String(sections[i]["id"]) == id:
			sections.remove_at(i)
	relayout()

func has_section(id: String) -> bool:
	return section_ids().has(id)

func section_ids() -> Array:
	var out: Array = []
	for s in sections:
		out.append(String(s["id"]))
	return out

## 取某一节当前的行。provider 每次刷新时调用，所以内容是活的。
func rows_of(section: Dictionary) -> Array:
	var p: Callable = section["provider"]
	if not p.is_valid():
		return []
	var r = p.call()
	return r if r is Array else []

func total_row_count() -> int:
	var n := 0
	for s in sections:
		n += maxi(rows_of(s).size(), 1)
	return n

# ---------------------------------------------------------------- 开关

## 面板额外轮询打开键 —— 不写进来的话，按 Q 打开后同一次按键会立刻又把它关掉。
func gate_actions() -> Array:
	var a: Array = NAV_ACTIONS.duplicate()
	a.append("open_panel")
	return a

func open() -> void:
	relayout()
	super()

func close() -> void:
	super()
	closed.emit()

func refresh() -> void:
	relayout()

# ---------------------------------------------------------------- 布局

func relayout() -> void:
	var h := TITLE_H + PAD
	for s in sections:
		h += HEAD_H + float(maxi(rows_of(s).size(), 1)) * PANEL_ROW_H + SEC_GAP
	h += PAD - SEC_GAP
	size = Vector2(width, maxf(h, 80.0))
	if is_inside_tree():
		_clamp()
	queue_redraw()

func _process(_delta: float) -> void:
	if not visible:
		return
	# Q 再按一次、或 Esc，都关闭。基类的行导航这里不需要，所以不调 super。
	if _pressed_edge("open_panel") or _pressed_edge("cancel"):
		close()

# ---------------------------------------------------------------- 默认各节

func _register_default_sections() -> void:
	register_section("status", "状态", _section_status)
	register_section("bag", "背包", _section_bag)
	register_section("progress", "进度", _section_progress)

func _section_status() -> Array:
	var ps := _ps()
	var hp := float(ps.get("player_hp"))
	var max_hp := maxf(float(ps.get("player_max_hp")), 0.001)
	var out: Array = [
		{"label": "血量", "value": "%d / %d" % [int(round(hp)), int(round(max_hp))], "ratio": hp / max_hp},
		{"label": "状态", "value": "倒下" if hp <= 0.0 else "正常", "ratio": -1.0},
	]
	var inv = _ps().get("inventory")
	if inv != null:
		var cap := int(inv.equip_capacity)
		out.append({
			"label": "装备容量",
			"value": "%d / %d" % [int(inv.used_capacity()), cap],
			"ratio": (float(inv.used_capacity()) / float(cap)) if cap > 0 else -1.0,
		})
	return out

## 背包。**函数和碎片都是物品**，所以这里是一张统一的清单 ——
## 只是各自标出用法（已装备 / 消耗品），不做分区。
func _section_bag() -> Array:
	var inv = _ps().get("inventory")
	if inv == null:
		return []
	var out: Array = []
	for raw in inv.ids():
		var id := String(raw)
		var n := int(inv.count_of(id))
		var tag := ""
		if bool(inv.is_equipped(id)):
			tag = "已装备"
		var def := ItemLibrary.get_item(id)
		if tag == "" and def != null and def.is_consumable():
			tag = "消耗品"
		var value := "×%d" % n
		if tag != "":
			value = "%s  ×%d" % [tag, n]
		if def != null and def.is_equipment():
			value = "容量%d  %s" % [int(def.capacity_cost), value]
		out.append({"label": ItemLibrary.display_name_of(id), "value": value, "ratio": -1.0})
	return out

## 只读 understood / defeated 两个字典 —— 面板不依赖 Progress 的具体方法，
## 换成别的数据源（或测试替身）时不用改这里。
func _section_progress() -> Array:
	var ps := _ps()
	var u: Dictionary = ps.get("understood")
	var d: Dictionary = ps.get("defeated")
	# 两种都发生过的只列在「理解过」里 —— 理解优先
	var only_defeated: Array = []
	for id in d.keys():
		if not u.has(id):
			only_defeated.append(id)
	return [
		{"label": "已理解", "value": str(u.size()), "ratio": -1.0},
		{"label": "暴算击败", "value": str(only_defeated.size()), "ratio": -1.0},
		{"label": "理解过", "value": _id_list(_sorted_keys(u)), "ratio": -1.0},
		{"label": "击败过", "value": _id_list(only_defeated), "ratio": -1.0},
	]

func _sorted_keys(d: Dictionary) -> Array:
	var out: Array = d.keys()
	out.sort()
	return out

## id -> 显示名。数据里找不到就退回 id 本身 —— 面板不认识具体单位。
func _display_name(id: String) -> String:
	var path := "res://data/npc/%s.tres" % id
	if ResourceLoader.exists(path):
		var d = load(path)
		if d != null:
			var n := String(d.get("display_name"))
			if n != "":
				return n
	return id

func _id_list(ids: Array) -> String:
	if ids.is_empty():
		return "（无）"
	var out: Array = []
	for id in ids:
		out.append(_display_name(String(id)))
	return "、".join(out)

# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	Win95.raised(self, Rect2(Vector2.ZERO, size))
	Win95.title_bar(self, title_rect(), title)

	var y := TITLE_H + PAD
	for s in sections:
		draw_string(ThemeDB.fallback_font, Vector2(PAD, y + 14.0), String(s["title"]),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, 12, Win95.TEXT)
		draw_line(Vector2(PAD, y + 18.0), Vector2(size.x - PAD, y + 18.0), Win95.SHADOW, 1.0)
		y += HEAD_H

		var rows := rows_of(s)
		if rows.is_empty():
			draw_string(ThemeDB.fallback_font, Vector2(PAD + 6.0, y + 13.0), "（空）",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Win95.TEXT_DISABLED)
			y += PANEL_ROW_H
		else:
			for row in rows:
				if row is Dictionary:
					_draw_row(row, y)
				y += PANEL_ROW_H
		y += SEC_GAP

func _draw_row(row: Dictionary, y: float) -> void:
	var label := String(row.get("label", ""))
	var value := String(row.get("value", ""))
	var ratio := float(row.get("ratio", -1.0))
	draw_string(ThemeDB.fallback_font, Vector2(PAD + 6.0, y + 13.0), label,
		HORIZONTAL_ALIGNMENT_LEFT, 110.0, 11, Win95.TEXT)
	if ratio >= 0.0:
		var bar := Rect2(PAD + 120.0, y + 4.0, maxf(size.x - PAD * 2.0 - 120.0 - 62.0, 24.0), 10.0)
		Win95.sunken(self, bar)
		var w := (bar.size.x - 4.0) * clampf(ratio, 0.0, 1.0)
		if w > 0.5:
			draw_rect(Rect2(bar.position + Vector2(2.0, 2.0), Vector2(w, bar.size.y - 4.0)), Color("000080"), true)
	draw_string(ThemeDB.fallback_font, Vector2(PAD, y + 13.0), value,
		HORIZONTAL_ALIGNMENT_RIGHT, size.x - PAD * 2.0, 11, Win95.TEXT)
