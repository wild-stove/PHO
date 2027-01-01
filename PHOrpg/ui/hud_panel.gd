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
## 底部：操作提示 + 上一次操作的结果
const FOOT_H := 30.0

## 面板数据的来源。默认走 Progress 全局；测试可以注入（编辑器的 autoload 是占位实例）。
var state_source: Object = null

var sections: Array = []

## 光标位置：索引到 ⟨action_rows()⟩，不是索引到某一行 —— 因为只有带 action 的行可选。
## **不叫 cursor**：父类 ⟨Win95ListWindow⟩ 已经有 ⟨cursor⟩ / ⟨move_cursor()⟩ / ⟨confirm_current()⟩，
## 盖掉会 Parse Error（Godot 不允许遮蔽父类成员）。
var focus_idx: int = 0
## 上一次操作的结果，画在底部。
var message: String = ""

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
	# 左右键翻页 —— **凡是轮询的键都必须进闸门**（坑 43）
	a.append("move_left")
	a.append("move_right")
	return a

func open() -> void:
	focus_idx = 0
	message = ""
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
	h += PAD - SEC_GAP + FOOT_H
	size = Vector2(width, maxf(h, 80.0))
	if is_inside_tree():
		_clamp()
	queue_redraw()

func _process(_delta: float) -> void:
	if not visible:
		return
	# Q 再按一次、或 Esc，都关闭。基类的行导航不适用（这里是「节」不是列表），所以不调 super。
	if _pressed_edge("open_panel") or _pressed_edge("cancel"):
		close()
		return
	if _pressed_edge("move_down"):
		move_focus(1)
	elif _pressed_edge("move_up"):
		move_focus(-1)
	if _pressed_edge("move_right"):
		turn_page(1)
	elif _pressed_edge("move_left"):
		turn_page(-1)
	if _pressed_edge("confirm"):
		activate_current()

# ---------------------------------------------------------------- 回忆面板（可操作）

## 当前**可操作**的行，顺序和画出来的顺序一致。
## 只有带 ⟨action⟩ 的行进来 —— 状态行、进度行都不可选。
func action_rows() -> Array:
	var out: Array = []
	for si in range(sections.size()):
		var rows := rows_of(sections[si])
		for ri in range(rows.size()):
			var row = rows[ri]
			if row is Dictionary and not (row.get("action", {}) as Dictionary).is_empty():
				out.append({"section": si, "row": ri, "action": row["action"]})
	return out

## 上下键：在**本页里**移动，到头绕回本页。跨页是**左右键**的事 —— 两者正交，不会互相干扰。
func move_focus(delta: int) -> void:
	var inv = _ps().get("inventory")
	if BagView.total(inv) <= 0:
		focus_idx = 0
		return
	focus_idx = BagView.step_in_page(inv, focus_idx, delta)
	message = ""
	relayout()

## 左右键：翻页。页由 ⟨focus_idx⟩ 推出来，所以只要改它，光标就跟着页走。
## 已经在头 / 尾页时不动（不绕回 —— 翻页绕回会让人分不清自己在第几页）。
func turn_page(step: int) -> void:
	var inv = _ps().get("inventory")
	if not BagView.can_turn(inv, focus_idx, step):
		return
	focus_idx = BagView.turn_page(inv, focus_idx, step)
	message = ""
	relayout()

## 执行光标所在行的动作，返回结果说明（同时记进 message 供绘制）。
func activate_current() -> String:
	var acts := action_rows()
	if acts.is_empty():
		return ""
	# acts 只含当前页的行，所以要按「本页第几个」取
	var slot := clampi(BagView.slot_of(focus_idx), 0, acts.size() - 1)
	message = perform(acts[slot]["action"])
	# 做完之后背包可能变了（用掉一个 / 状态翻转），光标要重新夹住
	focus_idx = clampi(focus_idx, 0, maxi(BagView.total(_ps().get("inventory")) - 1, 0))
	relayout()
	return message

## 回忆面板就做两件事：**穿上 / 脱下**函数、**使用**碎片。
## 具体是什么由行自己带过来（provider 决定），所以加新物品不用改这里。
func perform(action: Dictionary) -> String:
	var inv = _ps().get("inventory")
	if inv == null:
		return "（没有背包）"
	var id := String(action.get("id", ""))
	var name := ItemLibrary.display_name_of(id)
	match String(action.get("kind", "")):
		"equip":
			if inv.equip(id):
				var calc_cnt := 0
				for eid in inv.equipped:
					var ed := ItemLibrary.get_item(String(eid))
					if ed != null and ed.effect == ItemDefinition.Effect.CALC_ATTACK:
						calc_cnt += 1
				if calc_cnt >= 2 and is_inside_tree():
					var bar := get_tree().get_first_node_in_group("world_cmd_bar")
					if bar != null and bar.has_method("show_toast"):
						bar.call("show_toast", "只有最强的一台会生效。作者在复赛考场试过，还是寄了。", Color("#ffcb57"), 3.8)
				return "穿上 %s（容量 %d / %d）" % [name, int(inv.used_capacity()), int(inv.equip_capacity)]
			return "容量不够：已用 %d / %d，%s 要 %d —— 先脱下别的" % [
				int(inv.used_capacity()), int(inv.equip_capacity), name, Inventory.cost_of(id)]
		"unequip":
			inv.unequip(id)
			return "脱下 %s（容量 %d / %d）" % [name, int(inv.used_capacity()), int(inv.equip_capacity)]
		"use":
			return _use_item(inv, id)
	return ""

func _use_item(inv, id: String) -> String:
	var name := ItemLibrary.display_name_of(id)
	var def := ItemLibrary.get_item(id)
	if def == null:
		return "没有这件物品"
	if def.is_equipment():
		return "%s 是装备，穿上才生效" % name
	if not inv.has(id):
		return "背包里没有 %s" % name
	var fx = _ps().get("effects")
	if fx == null:
		return "（没有效果系统）"
	# 先算效果，再扣物品 —— 效果里可能读「连乘」这类状态
	var what: String = fx.apply(int(def.effect), float(def.amount), float(def.duration), _ps())
	inv.remove(id)
	var left := int(inv.count_of(id))
	if left > 0:
		return "%s：%s（剩 %d 个）" % [name, what, left]
	return "%s：%s（用完了）" % [name, what]

# ---------------------------------------------------------------- 默认各节

func _register_default_sections() -> void:
	register_section("status", "状态", _section_status)
	register_section("bag", "背包", _section_bag)
	register_section("progress", "进度", _section_progress)
	register_section("controls", "键位", _section_controls)

func _section_controls() -> Array:
	return [
		{"label": "移动 / 跳跃", "value": "WASD / 方向键", "ratio": -1.0},
		{"label": "交互 / 存档", "value": "E", "ratio": -1.0},
		{"label": "确认 / 取消", "value": "Enter·Space·J / Esc·K", "ratio": -1.0},
		{"label": "状态 / 调试终端", "value": "Q / ~", "ratio": -1.0},
	]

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
	if "player_lv" in ps:
		var lv := int(ps.get("player_lv"))
		var xp := int(ps.get("player_exp"))
		var need := int(ps.call("exp_to_next_level")) if ps.has_method("exp_to_next_level") else 0
		out.append({"label": "等级", "value": "LV %d（EXP %d，下级差 %d）" % [lv, xp, need], "ratio": -1.0})
	if "coupons" in ps:
		out.append({"label": "机构卷", "value": "%d 张" % int(ps.get("coupons")), "ratio": -1.0})
	return out

## 背包。**函数和碎片都是物品**，所以这里是一张统一的清单 ——
## 只是各自标出用法（已装备 / 消耗品），不做分区。
## 背包。与**战斗内菜单**共用 ⟨BagView⟩ —— 同一段代码，格式不会漂。
## 只画当前页（一页最多 4 行）。
func _section_bag() -> Array:
	var inv = _ps().get("inventory")
	if inv == null:
		return []
	return BagView.rows(inv, BagView.page_of(focus_idx))

## 节标题。背包节带上页码 —— 页码写进标题而不是占一行，否则一页就不止四行了。
func section_title(s: Dictionary) -> String:
	var t := String(s["title"])
	if String(s["id"]) == "bag":
		var inv = _ps().get("inventory")
		var label := BagView.page_label(inv, BagView.page_of(focus_idx))
		if label != "":
			t += "（" + label + "）"
	return t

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
	var rows: Array = [
		{"label": "已理解", "value": str(u.size()), "ratio": -1.0},
		{"label": "暴算击败", "value": str(only_defeated.size()), "ratio": -1.0},
	]
	rows.append_array(_wrap_id_rows("理解过", _sorted_keys(u)))
	rows.append_array(_wrap_id_rows("击败过", only_defeated))
	return rows

func _wrap_id_rows(label: String, ids: Array) -> Array:
	if ids.is_empty():
		return [{"label": label, "value": "（无）", "ratio": -1.0}]
	var max_w := maxf(width - PAD * 2.0 - 78.0, 120.0)
	var f := ThemeDB.fallback_font
	var lines_out: Array[String] = []
	var cur := ""
	for id in ids:
		var nm := _display_name(String(id))
		var cand := nm if cur == "" else (cur + "、" + nm)
		if cur != "" and f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > max_w:
			lines_out.append(cur)
			cur = nm
		else:
			cur = cand
	if cur != "":
		lines_out.append(cur)
	var out: Array = []
	for i in range(lines_out.size()):
		out.append({"label": label if i == 0 else "", "value": lines_out[i], "ratio": -1.0})
	return out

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

	var acts := action_rows()
	var slot := BagView.slot_of(focus_idx)
	var sel: Dictionary = acts[slot] if slot >= 0 and slot < acts.size() else {}
	var y := TITLE_H + PAD
	for si in range(sections.size()):
		var s: Dictionary = sections[si]
		draw_string(ThemeDB.fallback_font, Vector2(PAD, y + 14.0), section_title(s),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, 12, Win95.TEXT)
		draw_line(Vector2(PAD, y + 18.0), Vector2(size.x - PAD, y + 18.0), Win95.SHADOW, 1.0)
		y += HEAD_H

		var rows := rows_of(s)
		if rows.is_empty():
			draw_string(ThemeDB.fallback_font, Vector2(PAD + 6.0, y + 13.0), "（空）",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Win95.TEXT_DISABLED)
			y += PANEL_ROW_H
		else:
			for ri in range(rows.size()):
				var row = rows[ri]
				if row is Dictionary:
					if int(sel.get("section", -1)) == si and int(sel.get("row", -1)) == ri:
						draw_rect(Rect2(PAD - 4.0, y, size.x - PAD * 2.0 + 8.0, PANEL_ROW_H), Color(0.0, 0.0, 0.5, 0.16), true)
						draw_rect(Rect2(PAD - 5.0, y + 2.0, 3.0, PANEL_ROW_H - 4.0), Color("000080"), true)
					_draw_row(row, y)
				y += PANEL_ROW_H
		y += SEC_GAP

	# 底部：操作提示 + 上一次的结果
	var fy := size.y - PAD - FOOT_H
	draw_line(Vector2(PAD, fy), Vector2(size.x - PAD, fy), Win95.SHADOW, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(PAD, fy + 12.0),
		"上下键 选择   ·   左右键 翻页   ·   回车 使用 / 穿脱   ·   Q 或 Esc 关闭",
		HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, 10, Win95.TEXT_DISABLED)
	if message != "":
		draw_string(ThemeDB.fallback_font, Vector2(PAD, fy + 25.0), message,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, 11, Win95.TEXT)

	var item_id := selected_item_id()
	if item_id != "":
		ItemDescBox.draw_for_item(self, item_id, {
			"inv": _ps().get("inventory"),
			"prefer_side": ItemDescBox.SIDE_RIGHT,
			"title_h": TITLE_H,
			"title_font_size": 12,
		})

## 当前光标选中的背包物品 id；背包为空时返回空串。
func selected_item_id() -> String:
	var acts := action_rows()
	var slot := BagView.slot_of(focus_idx)
	if slot < 0 or slot >= acts.size():
		return ""
	var act: Dictionary = acts[slot].get("action", {})
	return String(act.get("id", ""))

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
