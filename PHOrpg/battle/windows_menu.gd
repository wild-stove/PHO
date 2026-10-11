class_name WindowsMenu
extends Control
## Windows 95 风格的行动菜单，**多层窗口**。按 Lv0/战斗系统框架.md + 需求修正：
##   - 灰色凸起按钮、带标题栏的窗口、3D 边框、系统字体
##   - 覆盖战场，初始在右侧，**可拖拽标题栏**（位置被限制在可视区内）
##   - 弹出时**整体放大 3 倍**（拾取碎片是个仪式感时刻）
##   - 鼠标点击 + 方向键上下 + 回车确认 + 取消返回上一层
##   - 四个选项选完**不是直接出结果**，而是进入下一层：
##       暴算 -> 按时序按键的小游戏 -> 准确度 -> 伤害
##       寻思 -> 对话选项 -> 选对才推进理解
##       回忆 -> **背包**（空背包也要能打开）-> 选一个使用
##       理解 -> 直接退出战斗
##   - 每个子页最后一行都是「← 返回」
##
## 血量已经拆成独立的 HealthPanel，这里不再画血条。

signal action_resolved(action: int, payload: Dictionary)

enum Page { ROOT, ATTACK, PONDER, RECALL }

const IDX_ATTACK := 0
const IDX_PONDER := 1
const IDX_RECALL := 2
const IDX_UNDERSTAND := 3
const ROOT_COUNT := 4
const ATTACK_ROWS := 5          ## 4 行内容 + 1 行返回

const IDEAL := 0.8
const RESOLVE_DELAY := 0.9

const FACE := Color("c0c0c0")
const LIGHT := Color("ffffff")
const HILIGHT := Color("dfdfdf")
const SHADOW := Color("808080")
const DARK := Color("000000")
const TITLE_BG := Color("000080")
const TITLE_TEXT := Color("ffffff")
const TEXT := Color("000000")
const TEXT_DISABLED := Color("8a8a8a")
const GOOD_ZONE := Color("1f7a1f")

const TITLE_H := 22.0
const PAD := 6.0
const ITEM_H := 26.0
const ITEM_GAP := 4.0
const HEADER_H := 24.0
const WIDTH := 260.0
const KEEP_X := 48.0
const KEEP_Y := 24.0

## 拾取碎片时菜单放大倍数
const OPEN_SCALE := 3.0
const BACK_LABEL := "← 返回"
const EMPTY_LABEL := "（背包是空的）"

@export var title: String = "行动"

var session: BattleSession
var page: int = Page.ROOT
var cursor: int = 0

var _pressed_item: int = -1
var _hover_item: int = -1
var _dragging: bool = false
var _drag_grab: Vector2 = Vector2.ZERO
var gate := InputGate.new()

## 背包页的页码。**只影响显示** —— 数据和动作都在 ⟨BagView⟩ 那边，和战斗外面板共用。
var bag_page: int = 0

const NAV_ACTIONS := ["move_up", "move_down", "confirm", "cancel"]

# ---------------------------------------------------------------- 背包（与战斗外面板共用）

func _inv():
	return session.inventory if session != null else null

func bag_page_count() -> int:
	return BagView.page_count(_inv())

## 当前页的背包行。格式与动作都来自 ⟨BagView⟩，两边本来就只有一段代码。
func bag_rows() -> Array:
	return BagView.rows(_inv(), bag_page)

var _beat_phase: float = 0.0
var _step: int = 0
var _accuracy_sum: float = 0.0
var _last_score: float = -1.0
var _attack_done: bool = false
var _done_timer: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	relayout()

# ---------------------------------------------------------------- 页面与行模型

func set_page(p: int) -> void:
	page = p
	cursor = 0
	if p == Page.ATTACK:
		_start_attack()
	relayout()

func back_to_root() -> void:
	page = Page.ROOT
	cursor = first_enabled()
	relayout()

func header_lines() -> Array:
	match page:
		Page.PONDER:
			return [session.enemy_line()] if session != null else [""]
		Page.RECALL:
			var label := BagView.page_label(_inv(), bag_page)
			return ["背包"] if label == "" else ["背包（%s）" % label]
	return []

func list_items() -> Array:
	match page:
		Page.ROOT:
			return ["暴算", "寻思", "回忆", "理解"]
		Page.PONDER:
			return session.ponder_options() if session != null else []
		Page.RECALL:
			var out: Array = []
			for r in bag_rows():
				out.append(BagView.row_text(r))
			return out
	return []

## 总行数：子页 = 内容行（至少一行占位）+ 一行「返回」
func row_count() -> int:
	match page:
		Page.ROOT:
			return ROOT_COUNT
		Page.ATTACK:
			return ATTACK_ROWS
		_:
			return maxi(list_items().size(), 1) + 1

func is_back_row(i: int) -> bool:
	if page == Page.ROOT:
		return false
	return i == row_count() - 1

## 这一行能不能选。背包空时的占位行不可选；「返回」永远可选。
func row_enabled(i: int) -> bool:
	if page == Page.ROOT:
		return is_enabled(i)
	if is_back_row(i):
		return true
	if page == Page.ATTACK:
		return false
	if page == Page.PONDER:
		return i < session.ponder_options().size()
	if page == Page.RECALL:
		return i < bag_rows().size()
	return false

func row_label(i: int) -> String:
	if is_back_row(i):
		return BACK_LABEL
	if page == Page.ATTACK:
		return ""
	var items := list_items()
	if i >= 0 and i < items.size():
		return String(items[i])
	return EMPTY_LABEL

# ---------------------------------------------------------------- 布局

func relayout() -> void:
	var head := float(header_lines().size()) * HEADER_H
	var rows := float(row_count())
	var list_h := rows * ITEM_H + maxf(rows - 1.0, 0.0) * ITEM_GAP
	size = Vector2(WIDTH, TITLE_H + PAD + head + list_h + PAD)
	_clamp_position()
	queue_redraw()

func title_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size.x, TITLE_H))

func item_rect(i: int) -> Rect2:
	var y := TITLE_H + PAD + float(header_lines().size()) * HEADER_H + float(i) * (ITEM_H + ITEM_GAP)
	return Rect2(PAD, y, size.x - PAD * 2.0, ITEM_H)

func item_at(local: Vector2) -> int:
	for i in range(row_count()):
		if item_rect(i).has_point(local):
			return i
	return -1

func scaled_size() -> Vector2:
	return size * scale

## 默认摆位：贴着可视区右下角、留 24px 边距。放大之后靠这个保证整窗可见。
func place_default() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	var s := scaled_size()
	position = Vector2(maxf(vp.x - s.x - 24.0, 24.0), maxf(vp.y - s.y - 24.0, 24.0))
	_clamp_position()

# ---------------------------------------------------------------- 可用性

func action_of(index: int) -> int:
	match index:
		IDX_ATTACK:
			return BattleSession.Action.ATTACK
		IDX_PONDER:
			return BattleSession.Action.PONDER
		IDX_RECALL:
			return BattleSession.Action.RECALL
		_:
			return BattleSession.Action.UNDERSTAND

func is_enabled(index: int) -> bool:
	if session == null:
		return false
	if index == IDX_UNDERSTAND:
		return session.can_understand()
	return true

func first_enabled() -> int:
	for i in range(ROOT_COUNT):
		if is_enabled(i):
			return i
	return IDX_ATTACK

func move_cursor(step: int) -> void:
	if step == 0 or page == Page.ATTACK:
		return
	# 翻页是**左右键**的事，上下键只在本页里走（见 turn_bag_page）
	var n := row_count()
	if n <= 0:
		return
	var i := cursor
	for _k in range(n):
		i = wrapi(i + step, 0, n)
		if row_enabled(i):
			cursor = i
			queue_redraw()
			return

# ---------------------------------------------------------------- 开关

func open(s: BattleSession) -> void:
	session = s
	page = Page.ROOT
	bag_page = 0
	cursor = first_enabled()
	scale = Vector2(OPEN_SCALE, OPEN_SCALE)
	visible = true
	gate.reset(gate_actions())
	relayout()
	place_default()

func close() -> void:
	session = null
	visible = false
	_dragging = false
	_pressed_item = -1
	gate.clear()

# ---------------------------------------------------------------- 时序小游戏

func _start_attack() -> void:
	_beat_phase = 0.0
	_step = 0
	_accuracy_sum = 0.0
	_last_score = -1.0
	_attack_done = false
	_done_timer = 0.0

func attack_step() -> int:
	return _step

func attack_accuracy() -> float:
	if _step <= 0:
		return 0.0
	return _accuracy_sum / float(_step)

func is_attack_done() -> bool:
	return _attack_done

func beat_phase() -> float:
	return _beat_phase

func feed_attack_key(action: String) -> float:
	if page != Page.ATTACK or session == null or _attack_done:
		return -1.0
	var seq := session.attack_sequence()
	if seq.is_empty() or not seq.has(action):
		return -1.0
	var expected: String = seq[mini(_step, seq.size() - 1)]
	var beat := session.attack_beat()
	var win := session.attack_window()
	var err := absf(_beat_phase - IDEAL) * beat
	var score := clampf(1.0 - err / win, 0.0, 1.0)
	if action != expected:
		score = 0.0
	_record_step(score)
	return score

func advance_beat(delta: float) -> void:
	if page != Page.ATTACK or session == null or _attack_done:
		return
	if session.attack_sequence().is_empty():
		_complete_attack()
		return
	_beat_phase += delta / session.attack_beat()
	queue_redraw()
	if _beat_phase > 1.0:
		_record_step(0.0)

func _record_step(score: float) -> void:
	_accuracy_sum += score
	_last_score = score
	_step += 1
	_beat_phase = 0.0
	if session != null and _step >= session.attack_sequence().size():
		_complete_attack()
	queue_redraw()

func _complete_attack() -> void:
	_attack_done = true
	_done_timer = 0.0
	queue_redraw()

func _resolve_attack() -> void:
	action_resolved.emit(BattleSession.Action.ATTACK, {"accuracy": attack_accuracy()})

# ---------------------------------------------------------------- 输入

## 本页需要闸门的动作：导航键 + 时序序列用到的键
func gate_actions() -> Array:
	var a: Array = NAV_ACTIONS.duplicate()
	# 左右键翻背包页 —— 凡是轮询的键都必须进闸门（坑 43）
	a.append("move_left")
	a.append("move_right")
	if session != null:
		a.append_array(session.attack_sequence())
	return a

func _pressed_edge(action: String) -> bool:
	return gate.pressed_edge(action)

func _process(delta: float) -> void:
	if not visible or session == null:
		return
	if page == Page.ATTACK:
		_attack_tick(delta)
		return

	if _pressed_edge("cancel"):
		if page != Page.ROOT:
			back_to_root()
		return
	if _pressed_edge("move_down"):
		move_cursor(1)
	if _pressed_edge("move_up"):
		move_cursor(-1)
	if page == Page.RECALL:
		if _pressed_edge("move_right"):
			turn_bag_page(1)
		elif _pressed_edge("move_left"):
			turn_bag_page(-1)
	if _pressed_edge("confirm"):
		confirm_current()

## 左右键翻背包页。光标夹到新页里。
func turn_bag_page(step: int) -> void:
	if page != Page.RECALL or bag_page_count() <= 1:
		return
	if step > 0 and bag_page >= bag_page_count() - 1:
		return
	if step < 0 and bag_page <= 0:
		return
	bag_page = clampi(bag_page + step, 0, bag_page_count() - 1)
	cursor = mini(cursor, maxi(bag_rows().size() - 1, 0))
	relayout()
	queue_redraw()

func _attack_tick(delta: float) -> void:
	if _pressed_edge("cancel"):
		back_to_root()
		return
	if _attack_done:
		_done_timer += delta
		if _done_timer >= RESOLVE_DELAY:
			_resolve_attack()
		return
	for a in session.attack_sequence():
		if _pressed_edge(a):
			feed_attack_key(a)
			return
	advance_beat(delta)

func confirm_current() -> void:
	if page == Page.ROOT:
		_enter_page(cursor)
		return
	if page == Page.ATTACK:
		return
	if is_back_row(cursor):
		back_to_root()
		return
	if not row_enabled(cursor):
		return
	if page == Page.PONDER:
		action_resolved.emit(BattleSession.Action.PONDER, {"choice": cursor})
	elif page == Page.RECALL:
		var rows := bag_rows()
		if cursor >= 0 and cursor < rows.size():
			var act: Dictionary = rows[cursor]["action"]
			action_resolved.emit(BattleSession.Action.RECALL, {"item": String(act.get("id", ""))})

func _enter_page(index: int) -> void:
	if not is_enabled(index):
		return
	match index:
		IDX_ATTACK:
			if session.attack_sequence().is_empty():
				action_resolved.emit(BattleSession.Action.ATTACK, {"accuracy": 1.0})
			else:
				set_page(Page.ATTACK)
		IDX_PONDER:
			if session.ponder_options().is_empty():
				action_resolved.emit(BattleSession.Action.PONDER, {"choice": session.ponder_correct()})
			else:
				set_page(Page.PONDER)
		IDX_RECALL:
			# 背包**永远能打开**，空背包也要显示（里面是占位行 + 返回）
			bag_page = 0
			set_page(Page.RECALL)
		_:
			action_resolved.emit(BattleSession.Action.UNDERSTAND, {})

# ---------------------------------------------------------------- 拖拽

## 夹在可视区内：水平至少留 KEEP_X 像素，垂直至少留标题栏 KEEP_Y 像素。
## 按**缩放后**的尺寸算，否则放大 3 倍后会溢出。
func clamp_to(viewport: Vector2) -> void:
	var s := scaled_size()
	position.x = clampf(position.x, KEEP_X - s.x, viewport.x - KEEP_X)
	position.y = clampf(position.y, 0.0, viewport.y - KEEP_Y)

func _clamp_position() -> void:
	if not is_inside_tree():
		return
	clamp_to(get_viewport_rect().size)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if title_rect().has_point(mb.position):
				_dragging = true
				_drag_grab = mb.position
			else:
				var i := item_at(mb.position)
				if i >= 0:
					cursor = i
					_pressed_item = i
			queue_redraw()
			accept_event()
			return
		if _dragging:
			_dragging = false
			accept_event()
			return
		if _pressed_item >= 0:
			var idx := _pressed_item
			_pressed_item = -1
			if item_at(mb.position) == idx and row_enabled(idx):
				cursor = idx
				if page == Page.ATTACK:
					if is_back_row(idx):
						back_to_root()
				else:
					confirm_current()
			queue_redraw()
			accept_event()
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			# 局部坐标要乘上缩放，否则鼠标和窗口会脱节
			position += (mm.position - _drag_grab) * scale
			_clamp_position()
			accept_event()
			return
		var h := item_at(mm.position)
		if h != _hover_item:
			_hover_item = h
			queue_redraw()

# ---------------------------------------------------------------- 绘制

func _draw() -> void:
	_draw_raised(Rect2(Vector2.ZERO, size), FACE)
	var t := title_rect()
	draw_rect(Rect2(t.position + Vector2(3.0, 3.0), t.size - Vector2(6.0, 5.0)), TITLE_BG, true)
	var cap := title
	if page != Page.ROOT:
		cap = title + " · " + _page_name()
	draw_string(ThemeDB.fallback_font, t.position + Vector2(8.0, 15.0), cap,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TITLE_TEXT)

	var head := header_lines()
	for i in range(head.size()):
		var hy := TITLE_H + PAD + float(i) * HEADER_H + 12.0
		draw_string(ThemeDB.fallback_font, Vector2(PAD + 4.0, hy), String(head[i]),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0 - 8.0, 12, TEXT)

	if page == Page.ATTACK:
		_draw_attack_rows()
		_draw_row(ATTACK_ROWS - 1)
		return
	for i in range(row_count()):
		_draw_row(i)

func _page_name() -> String:
	match page:
		Page.ATTACK:
			return "暴算"
		Page.PONDER:
			return "寻思"
		Page.RECALL:
			return "回忆"
	return ""

func _draw_row(i: int) -> void:
	var r := item_rect(i)
	if _pressed_item == i:
		_draw_sunken(r, FACE)
	else:
		_draw_raised(r, FACE)
	var enabled := row_enabled(i)
	var col := TEXT if enabled else TEXT_DISABLED
	var dx := 15.0 if (_pressed_item == i or _hover_item == i) else 14.0
	var label := row_label(i)
	var size_px := 13
	if is_back_row(i):
		col = TEXT
		size_px = 12
	draw_string(ThemeDB.fallback_font, r.position + Vector2(dx, 18.0), label,
		HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24.0, size_px, col)
	if i == cursor and enabled and page != Page.ATTACK:
		_draw_focus(Rect2(r.position + Vector2(3.0, 3.0), r.size - Vector2(6.0, 6.0)))

func _draw_attack_rows() -> void:
	var seq := session.attack_sequence()
	var r0 := item_rect(0)
	_draw_sunken(r0, FACE)
	var x := r0.position.x + 8.0
	for i in range(seq.size()):
		var done := i < _step
		var cur := i == _step
		var col := TEXT_DISABLED
		if done:
			col = GOOD_ZONE
		elif cur:
			col = TEXT
		draw_string(ThemeDB.fallback_font, Vector2(x, r0.position.y + 18.0), String(seq[i]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		x += 54.0

	var rb := item_rect(1)
	_draw_sunken(rb, FACE)
	var inner := Rect2(rb.position + Vector2(4.0, 4.0), Vector2(rb.size.x - 8.0, rb.size.y - 8.0))
	draw_rect(inner, Color("202020"), true)
	var win_ratio := clampf(session.attack_window() / session.attack_beat(), 0.02, 0.45)
	var gx := inner.position.x + inner.size.x * clampf(IDEAL - win_ratio, 0.0, 1.0)
	var gw := inner.size.x * minf(win_ratio * 2.0, 0.9)
	draw_rect(Rect2(gx, inner.position.y, gw, inner.size.y), GOOD_ZONE, true)
	var px := inner.position.x + inner.size.x * clampf(_beat_phase, 0.0, 1.0)
	draw_rect(Rect2(px - 1.5, inner.position.y, 3.0, inner.size.y), LIGHT, true)

	var rr := item_rect(2)
	draw_string(ThemeDB.fallback_font, rr.position + Vector2(2.0, 16.0), _attack_result_text(),
		HORIZONTAL_ALIGNMENT_LEFT, rr.size.x, 12, TEXT)

	var rh := item_rect(3)
	draw_string(ThemeDB.fallback_font, rh.position + Vector2(2.0, 16.0), "按提示顺序按键；越接近绿区伤害越高",
		HORIZONTAL_ALIGNMENT_LEFT, rh.size.x, 11, TEXT_DISABLED)

func _attack_result_text() -> String:
	if _attack_done:
		return "准确度 %d%%" % int(round(attack_accuracy() * 100.0))
	if _last_score >= 0.0:
		return "上一拍 %d%%" % int(round(_last_score * 100.0))
	return "第 %d / %d 拍" % [_step + 1, session.attack_sequence().size()]

# ---------------------------------------------------------------- Win95 边框

func _draw_raised(r: Rect2, fill: Color) -> void:
	draw_rect(r, fill, true)
	var p := r.position
	var e := r.end
	draw_line(p, Vector2(e.x, p.y), LIGHT, 1.0)
	draw_line(p, Vector2(p.x, e.y), LIGHT, 1.0)
	draw_line(Vector2(p.x, e.y - 1.0), e - Vector2.ONE, DARK, 1.0)
	draw_line(Vector2(e.x - 1.0, p.y), e - Vector2.ONE, DARK, 1.0)
	var q := p + Vector2.ONE
	var f := e - Vector2.ONE
	draw_line(q, Vector2(f.x, q.y), HILIGHT, 1.0)
	draw_line(q, Vector2(q.x, f.y), HILIGHT, 1.0)
	draw_line(Vector2(q.x, f.y - 1.0), f - Vector2.ONE, SHADOW, 1.0)
	draw_line(Vector2(f.x - 1.0, q.y), f - Vector2.ONE, SHADOW, 1.0)

func _draw_sunken(r: Rect2, fill: Color) -> void:
	draw_rect(r, fill, true)
	var p := r.position
	var e := r.end
	draw_line(p, Vector2(e.x, p.y), SHADOW, 1.0)
	draw_line(p, Vector2(p.x, e.y), SHADOW, 1.0)
	draw_line(Vector2(p.x, e.y - 1.0), e - Vector2.ONE, LIGHT, 1.0)
	draw_line(Vector2(e.x - 1.0, p.y), e - Vector2.ONE, LIGHT, 1.0)
	var q := p + Vector2.ONE
	var f := e - Vector2.ONE
	draw_line(q, Vector2(f.x, q.y), DARK, 1.0)
	draw_line(q, Vector2(q.x, f.y), DARK, 1.0)
	draw_line(Vector2(q.x, f.y - 1.0), f - Vector2.ONE, HILIGHT, 1.0)
	draw_line(Vector2(f.x - 1.0, q.y), f - Vector2.ONE, HILIGHT, 1.0)

func _draw_focus(r: Rect2) -> void:
	var dash := 3.0
	var x := r.position.x
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(minf(x + dash, r.end.x), r.position.y), DARK, 1.0)
		draw_line(Vector2(x, r.end.y - 1.0), Vector2(minf(x + dash, r.end.x), r.end.y - 1.0), DARK, 1.0)
		x += dash * 2.0
	var y := r.position.y
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.position.x, minf(y + dash, r.end.y)), DARK, 1.0)
		draw_line(Vector2(r.end.x - 1.0, y), Vector2(r.end.x - 1.0, minf(y + dash, r.end.y)), DARK, 1.0)
		y += dash * 2.0
