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

enum Page { ROOT, TARGET, ATTACK, PONDER, RECALL }

const IDX_ATTACK := 0
const IDX_PONDER := 1
const IDX_RECALL := 2
const IDX_UNDERSTAND := 3
const ROOT_COUNT := 4
const ATTACK_ROWS := 5          ## 4 行内容 + 1 行返回

const IDEAL := 0.22             ## 靶线 L 在标尺中的归一化位置（Deltarune 式左侧固定判定线）
const LEAD_IN := 0.85           ## 第一根标尺到达靶线 L 的预读时间（秒），杜绝开局突袭
const TRAVEL_TIME := 0.95       ## 标尺从右端 (1.0) 滑到靶线 L (0.22) 的总耗时（秒）
const RESOLVE_DELAY := 0.45

const FACE := Color("c0c0c0")
const LIGHT := Color("ffffff")
const HILIGHT := Color("dfdfdf")
const SHADOW := Color("808080")
const DARK := Color("000000")
const TITLE_BG := Color("000080")
const TITLE_TEXT := Color("ffffff")
const TEXT := Color("000000")
const TEXT_DISABLED := Color("8a8a8a")
const GOOD_ZONE := Color("2e9c4a")
const CRIT_ZONE := Color("f5c542")
const GRAZE_ZONE := Color("b88332")
const MISS_COL := Color("d64545")
const TRACK_BG := Color("141926")
const BAR_ACTIVE := Color("7cf0ff")
const BAR_QUEUED := Color("7a8ba8")

const TITLE_H := 30.0
const PAD := 10.0
const ITEM_H := 42.0
const ITEM_GAP := 6.0
const HEADER_H := 32.0
const WIDTH := 440.0
const KEEP_X := 64.0
const KEEP_Y := 30.0

## 原生高清 1.0 倍绘制（告别 3× 拉伸模糊，与 HealthPanel / BattleDialogueWindow 字体锐度统一）
const OPEN_SCALE := 1.0
const BACK_LABEL := "← 返回"
const EMPTY_LABEL := "（背包是空的）"

@export var title: String = "行动"
## true 时参考《三角符文》：打开菜单或返回根页时，按方向键前光标不选中任何选项（防止误按确认秒选第一项）
@export var start_unselected: bool = false

var session: BattleSession
var page: int = Page.ROOT
var cursor: int = 0
var _pending_action: int = -1
var _target_indices: Array[int] = []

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

var chapter_skin: String = "lv0"

func set_chapter_skin(skin: String) -> void:
	chapter_skin = skin
	if skin == "lv1":
		attack_theme = {
			"target_mark": "ω₀",
			"zone_mark": "±Δφ",
			"grade_super": "共振!!",
			"grade_perfect": "同步",
			"grade_good": "耦合",
			"grade_graze": "阻尼",
			"grade_miss": "失谐",
			"hint": "脉冲经过 [ω₀] 时按确认键 / 左键（压中白金细线 1.65×）",
		}
	else:
		attack_theme = {
			"target_mark": "L",
			"zone_mark": "±ε",
			"grade_super": "极限!!",
			"grade_perfect": "精确",
			"grade_good": "收敛",
			"grade_graze": "近似",
			"grade_miss": "发散",
			"hint": "标尺经过 [L] 时按确认键 / 左键（压中白金细线 1.65×）",
		}
	queue_redraw()

## 暴算标尺的主题文案（Lv0 为高数收敛主题；下一章节更换主题时按章节替换此字典即可）
var attack_theme: Dictionary = {
	"target_mark": "L",
	"zone_mark": "±ε",
	"grade_super": "极限!!",
	"grade_perfect": "精确",
	"grade_good": "收敛",
	"grade_graze": "近似",
	"grade_miss": "发散",
	"hint": "标尺经过 [L] 时按确认键 / 左键（压中白金细线 1.65×）",
}

var _attack_time: float = 0.0
var _attack_bars: Array = []    ## 每项: {target_time: float, judged: bool, score: float, grade: String, hit_x: float}
var _hit_flashes: Array = []    ## 每项: {x: float, color: Color, label: String, age: float, duration: float}
var _step: int = 0
var _accuracy_sum: float = 0.0
var _last_score: float = -1.0
var _last_grade: String = ""
var _attack_done: bool = false
var _done_timer: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	relayout()

# ---------------------------------------------------------------- 页面与行模型

func set_page(p: int) -> void:
	page = p
	cursor = -1 if (start_unselected and p != Page.ATTACK) else 0
	if p == Page.ATTACK:
		_start_attack()
	relayout()

func back_to_root() -> void:
	page = Page.ROOT
	cursor = -1 if start_unselected else first_enabled()
	relayout()

func header_lines() -> Array:
	match page:
		Page.TARGET:
			match _pending_action:
				IDX_ATTACK: return ["选择暴算目标"]
				IDX_PONDER: return ["选择寻思目标"]
				_: return ["选择理解目标"]
		Page.PONDER:
			return [session.enemy_line()] if session != null else [""]
		Page.RECALL:
			var label := BagView.page_label(_inv(), bag_page)
			return ["背包"] if label == "" else ["背包（%s）" % label]
	return []

func list_items() -> Array:
	match page:
		Page.ROOT:
			var ponder_lbl := "寻思"
			var understand_lbl := "理解"
			if session != null:
				if session.can_understand():
					understand_lbl = "理解  ✦ 可收束"
				elif session.primary_definition() != null and session.primary_definition().id == "int_face":
					ponder_lbl = "寻思  ← 可对话了解"
			return ["暴算", ponder_lbl, "回忆", understand_lbl]
		Page.TARGET:
			var out: Array = []
			if session != null:
				for idx in _target_indices:
					out.append(session.target_menu_label(idx))
			return out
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
	if page == Page.TARGET:
		return i < _target_indices.size()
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

## 默认摆位：停靠在战场右半侧内部（x=634..1074），垂直居中于战场 (y=140..600)，
## 严格不与顶部 HealthPanel (y<=130) 或底部 BattleDialogueWindow (y>=612) 重叠。
func place_default() -> void:
	var vp := ViewportFrame.GAME_SIZE
	var s := scaled_size()
	var right_x := minf(1090.0 - s.x - 16.0, vp.x - s.x - 24.0)
	var mid_y := 140.0 + (460.0 - s.y) * 0.5
	position = Vector2(maxf(right_x, 24.0), clampf(mid_y, 148.0, maxf(600.0 - s.y - 8.0, 148.0)))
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
	if index == IDX_PONDER:
		return session.can_ponder()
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
	if cursor < 0:
		var start_i := 0 if step > 0 else n - 1
		var s := 1 if step > 0 else -1
		for k in range(n):
			var idx := wrapi(start_i + k * s, 0, n)
			if row_enabled(idx):
				cursor = idx
				queue_redraw()
				return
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
	cursor = -1 if start_unselected else first_enabled()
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

# ---------------------------------------------------------------- 时序小游戏（单键收敛标尺）

func _start_attack() -> void:
	_attack_time = 0.0
	_attack_bars.clear()
	_hit_flashes.clear()
	_step = 0
	_accuracy_sum = 0.0
	_last_score = -1.0
	_last_grade = ""
	_attack_done = false
	_done_timer = 0.0
	if session == null:
		return
	var count := session.attack_sequence().size()
	var beat := session.attack_beat()
	for i in range(count):
		_attack_bars.append({
			"target_time": LEAD_IN + float(i) * beat,
			"judged": false,
			"score": 0.0,
			"grade": "",
			"hit_x": IDEAL,
		})

func attack_step() -> int:
	return _step

func attack_accuracy() -> float:
	if _step <= 0:
		return 0.0
	return _accuracy_sum / float(_step)

func is_attack_done() -> bool:
	return _attack_done

func attack_time() -> float:
	return _attack_time

## 兼容查询：返回当前待击打标尺的归一化 X 位置（1.0=右端，IDEAL=靶线 L，0.0=左端）
func beat_phase() -> float:
	var idx := _next_unjudged_index()
	if idx < 0:
		return IDEAL
	return _bar_x(float(_attack_bars[idx]["target_time"]))

func _bar_speed() -> float:
	return (1.0 - IDEAL) / TRAVEL_TIME

func _bar_x(target_time: float) -> float:
	return IDEAL + (target_time - _attack_time) * _bar_speed()

func _next_unjudged_index() -> int:
	for i in range(_attack_bars.size()):
		if not bool(_attack_bars[i]["judged"]):
			return i
	return -1

## 单键判定：只响应确认键（或左键点击）。离靶线过远时的误触会被忽略，不白扣分。
func feed_attack_key(action: String = "confirm") -> float:
	if page != Page.ATTACK or session == null or _attack_done:
		return -1.0
	if action != "confirm":
		return -1.0
	var idx := _next_unjudged_index()
	if idx < 0:
		return -1.0
	var bar: Dictionary = _attack_bars[idx]
	var win := session.attack_window()
	var err := absf(_attack_time - float(bar["target_time"]))
	var max_reach := win * 1.45
	if err > max_reach:
		return -1.0
	var score := 0.0
	var grade := String(attack_theme.get("grade_miss", "发散"))
	var col := MISS_COL
	if err <= win * 0.11:
		# 极窄超高伤害暴击心（保留正常伤害区间不变，精准压中心线获得 1.65× 超高伤害）
		score = 1.65
		grade = String(attack_theme.get("grade_super", "极限!!"))
		col = Color("ffffff")
	elif err <= win * 0.30:
		score = 1.0
		grade = String(attack_theme.get("grade_perfect", "精确"))
		col = CRIT_ZONE
	elif err <= win * 0.85:
		var t := (err - win * 0.30) / maxf(win * 0.55, 0.001)
		score = lerpf(0.92, 0.65, clampf(t, 0.0, 1.0))
		grade = String(attack_theme.get("grade_good", "收敛"))
		col = GOOD_ZONE
	else:
		var t := (err - win * 0.85) / maxf(win * 0.60, 0.001)
		score = lerpf(0.55, 0.30, clampf(t, 0.0, 1.0))
		grade = String(attack_theme.get("grade_graze", "近似"))
		col = GRAZE_ZONE
	var hx := clampf(_bar_x(float(bar["target_time"])), 0.0, 1.0)
	_judge_bar(idx, score, grade, col, hx)
	return score

func advance_beat(delta: float) -> void:
	if page != Page.ATTACK or session == null or _attack_done:
		return
	if _attack_bars.is_empty():
		_complete_attack()
		return
	_attack_time += delta
	_tick_flashes(delta)
	var miss_after := session.attack_window() * 1.15
	for i in range(_attack_bars.size()):
		var bar: Dictionary = _attack_bars[i]
		if bool(bar["judged"]):
			continue
		if _attack_time - float(bar["target_time"]) > miss_after:
			_judge_bar(i, 0.0, String(attack_theme.get("grade_miss", "发散")), MISS_COL, IDEAL)
	queue_redraw()

func _tick_flashes(delta: float) -> void:
	var keep: Array = []
	for f in _hit_flashes:
		f["age"] = float(f["age"]) + delta
		if float(f["age"]) < float(f["duration"]):
			keep.append(f)
	_hit_flashes = keep

func _judge_bar(idx: int, score: float, grade: String, col: Color, hx: float) -> void:
	var bar: Dictionary = _attack_bars[idx]
	bar["judged"] = true
	bar["score"] = score
	bar["grade"] = grade
	bar["hit_x"] = hx
	_attack_bars[idx] = bar
	_accuracy_sum += score
	_last_score = score
	_last_grade = grade
	_step += 1
	_hit_flashes.append({
		"x": hx,
		"color": col,
		"label": grade,
		"age": 0.0,
		"duration": 0.42,
	})
	if _step >= _attack_bars.size():
		_complete_attack()
	queue_redraw()

func _complete_attack() -> void:
	_attack_done = true
	_done_timer = 0.0
	queue_redraw()

func _resolve_attack() -> void:
	var tidx := session.selected_target if session != null else 0
	action_resolved.emit(BattleSession.Action.ATTACK, {"accuracy": attack_accuracy(), "target": tidx})

# ---------------------------------------------------------------- 输入

## 本页需要闸门的动作：导航键 + 左右翻页键（单键暴算复用 confirm）
func gate_actions() -> Array:
	var a: Array = NAV_ACTIONS.duplicate()
	# 左右键翻背包页 —— 凡是轮询的键都必须进闸门（坑 43）
	a.append("move_left")
	a.append("move_right")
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

## 支持数字键 1-9 直接点击对应菜单项（无需先移动光标）
func _input(event: InputEvent) -> void:
	if not visible or session == null or page == Page.ATTACK:
		return
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	var num_idx := -1
	if k.keycode >= KEY_1 and k.keycode <= KEY_9:
		num_idx = k.keycode - KEY_1
	elif k.keycode >= KEY_KP_1 and k.keycode <= KEY_KP_9:
		num_idx = k.keycode - KEY_KP_1
	if num_idx < 0 or num_idx >= row_count():
		return
	if is_back_row(num_idx) or not row_enabled(num_idx):
		return
	cursor = num_idx
	queue_redraw()
	confirm_current()
	get_viewport().set_input_as_handled()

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

func _is_int_face_tutorial() -> bool:
	return session != null and session.primary_definition() != null and session.primary_definition().id == "int_face"

func _in_tutorial_slow_zone() -> bool:
	if not _is_int_face_tutorial() or _attack_done:
		return false
	var idx := _next_unjudged_index()
	if idx < 0:
		return false
	var win := session.attack_window()
	var remain := float(_attack_bars[idx]["target_time"]) - _attack_time
	return remain <= win * 1.10 and remain >= -win * 0.55

func _attack_tick(delta: float) -> void:
	if _pressed_edge("cancel"):
		back_to_root()
		return
	if _attack_done:
		_tick_flashes(delta)
		_done_timer += delta
		queue_redraw()
		if _done_timer >= RESOLVE_DELAY:
			_resolve_attack()
		return
	if _pressed_edge("confirm"):
		feed_attack_key("confirm")
	var eff_delta := delta * 0.16 if _in_tutorial_slow_zone() else delta
	advance_beat(eff_delta)

func confirm_current() -> void:
	if cursor < 0:
		return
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
	if page == Page.TARGET:
		if cursor >= 0 and cursor < _target_indices.size():
			session.selected_target = _target_indices[cursor]
			_execute_action_for_target(_pending_action)
	elif page == Page.PONDER:
		action_resolved.emit(BattleSession.Action.PONDER, {"choice": cursor, "target": session.selected_target})
	elif page == Page.RECALL:
		var rows := bag_rows()
		if cursor >= 0 and cursor < rows.size():
			var act: Dictionary = rows[cursor]["action"]
			action_resolved.emit(BattleSession.Action.RECALL, {"item": String(act.get("id", ""))})

func _enter_page(index: int) -> void:
	if not is_enabled(index):
		return
	if index == IDX_RECALL:
		# 背包**永远能打开**，空背包也要显示（里面是占位行 + 返回）
		bag_page = 0
		set_page(Page.RECALL)
		return
	if index == IDX_UNDERSTAND:
		# 「理解」一次理解所有已达标的目标，无需选目标子页
		action_resolved.emit(BattleSession.Action.UNDERSTAND, {})
		return
	var targets: Array[int] = session.active_enemy_indices()
	if targets.size() > 1:
		_pending_action = index
		_target_indices = targets
		set_page(Page.TARGET)
		return
	if targets.size() == 1:
		session.selected_target = targets[0]
	_execute_action_for_target(index)

func _execute_action_for_target(index: int) -> void:
	match index:
		IDX_ATTACK:
			if session.attack_sequence().is_empty():
				action_resolved.emit(BattleSession.Action.ATTACK, {"accuracy": 1.0, "target": session.selected_target})
			else:
				set_page(Page.ATTACK)
		IDX_PONDER:
			if session.ponder_options().is_empty():
				action_resolved.emit(BattleSession.Action.PONDER, {"choice": session.ponder_correct(), "target": session.selected_target})
			else:
				set_page(Page.PONDER)
		_:
			action_resolved.emit(BattleSession.Action.UNDERSTAND, {"target": session.selected_target})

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
	clamp_to(ViewportFrame.GAME_SIZE)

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
				if page == Page.ATTACK and not is_back_row(i) and not _attack_done:
					feed_attack_key("confirm")
				elif i >= 0:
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
	draw_string(ThemeDB.fallback_font, t.position + Vector2(12.0, 21.0), cap,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TITLE_TEXT)

	var head := header_lines()
	for i in range(head.size()):
		var hy := TITLE_H + PAD + float(i) * HEADER_H + 20.0
		draw_string(ThemeDB.fallback_font, Vector2(PAD + 6.0, hy), String(head[i]),
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0 - 12.0, 16, TEXT)

	if page == Page.ATTACK:
		_draw_attack_rows()
		_draw_row(ATTACK_ROWS - 1)
		return
	for i in range(row_count()):
		_draw_row(i)
	if page == Page.RECALL:
		var item_id := selected_bag_item_id()
		if item_id != "":
			ItemDescBox.draw_for_item(self, item_id, {
				"inv": _inv(),
				"prefer_side": ItemDescBox.SIDE_LEFT,
				"title_h": TITLE_H,
				"title_font_size": 15,
			})

## 当前「回忆」页光标所选物品的 id；若停在「← 返回」或空背包则返回空串。
func selected_bag_item_id() -> String:
	if page != Page.RECALL:
		return ""
	var rows := bag_rows()
	if cursor < 0 or cursor >= rows.size():
		return ""
	var row: Dictionary = rows[cursor]
	var act: Dictionary = row.get("action", {})
	return String(act.get("id", ""))

func _page_name() -> String:
	match page:
		Page.TARGET:
			return "选目标"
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
	var dx := 19.0 if (_pressed_item == i or _hover_item == i) else 18.0
	var label := row_label(i)
	var size_px := 18
	if is_back_row(i):
		col = TEXT
		size_px = 16
	elif page != Page.ATTACK and i < 9 and label != "" and label != EMPTY_LABEL:
		label = "[%d] %s" % [i + 1, label]
	draw_string(ThemeDB.fallback_font, r.position + Vector2(dx, r.size.y * 0.5 + 6.0), label,
		HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 32.0, size_px, col)
	if i == cursor and enabled and page != Page.ATTACK:
		_draw_focus(Rect2(r.position + Vector2(4.0, 4.0), r.size - Vector2(8.0, 8.0)))

func _draw_attack_rows() -> void:
	var font := ThemeDB.fallback_font
	var total := _attack_bars.size()

	# Row 0: 打击进度指示灯 + 右侧实时准确度/档位
	var r0 := item_rect(0)
	_draw_sunken(r0, FACE)
	var dot_r := 8.0
	var dot_gap := 26.0
	var dx := r0.position.x + 22.0
	var dy := r0.position.y + r0.size.y * 0.5
	for i in range(total):
		var bar: Dictionary = _attack_bars[i]
		var fill := Color("3b4252")
		if bool(bar["judged"]):
			var sc := float(bar["score"])
			if sc >= 0.98:
				fill = CRIT_ZONE
			elif sc >= 0.60:
				fill = GOOD_ZONE
			elif sc > 0.0:
				fill = GRAZE_ZONE
			else:
				fill = MISS_COL
		elif i == _next_unjudged_index():
			fill = BAR_ACTIVE
		draw_circle(Vector2(dx, dy), dot_r + 1.5, DARK)
		draw_circle(Vector2(dx, dy), dot_r, fill)
		dx += dot_gap
	draw_string(font, Vector2(r0.position.x + 10.0, r0.position.y + r0.size.y * 0.5 + 6.0), _attack_result_text(),
		HORIZONTAL_ALIGNMENT_RIGHT, r0.size.x - 22.0, 17, TEXT)

	# Rows 1 + 2 合并为高对比度「单键收敛标尺」轨道（90px 原生高清高度）
	var r1 := item_rect(1)
	var r2 := item_rect(2)
	var gauge_outer := Rect2(r1.position, Vector2(r1.size.x, r2.end.y - r1.position.y))
	_draw_sunken(gauge_outer, FACE)
	var inner := Rect2(gauge_outer.position + Vector2(5.0, 5.0), gauge_outer.size - Vector2(10.0, 10.0))
	draw_rect(inner, Color("09171e") if chapter_skin == "lv1" else TRACK_BG, true)

	# 数轴中线与刻度（第 1 章切换为示波器谐振网格 + 实时载波正弦！）
	var mid_y := inner.position.y + inner.size.y * 0.5
	if chapter_skin == "lv1":
		for k in range(1, 10):
			var tx := inner.position.x + inner.size.x * (float(k) * 0.1)
			draw_line(Vector2(tx, inner.position.y), Vector2(tx, inner.end.y), Color(0.24, 0.72, 0.76, 0.18), 1.0)
		for row_g in [-1.0, 0.0, 1.0]:
			var gy: float = mid_y + float(row_g) * (inner.size.y * 0.28)
			draw_line(Vector2(inner.position.x, gy), Vector2(inner.end.x, gy), Color(0.24, 0.72, 0.76, 0.22 if is_zero_approx(float(row_g)) else 0.12), 1.0)
		var wave_pts := PackedVector2Array()
		for wi in range(41):
			var frac := float(wi) / 40.0
			var wx := inner.position.x + inner.size.x * frac
			var wy := mid_y + sin(frac * TAU * 3.0 - _attack_time * 7.5) * (inner.size.y * 0.26)
			wave_pts.append(Vector2(wx, wy))
		draw_polyline(wave_pts, Color(0.37, 0.95, 0.90, 0.34), 1.6)
	else:
		draw_line(Vector2(inner.position.x, mid_y), Vector2(inner.end.x, mid_y), Color(1, 1, 1, 0.14), 1.0)
		for k in range(1, 10):
			var tx := inner.position.x + inner.size.x * (float(k) * 0.1)
			draw_line(Vector2(tx, inner.end.y - 8.0), Vector2(tx, inner.end.y), Color(1, 1, 1, 0.16), 1.0)

	# 判定区带（外围近似 -> 绿区收敛 ±ε -> 金色精确 -> 极窄白金超高伤害核心）
	var spd := _bar_speed()
	var win := session.attack_window()
	var graze_w := win * 1.45 * spd
	var good_w := win * 0.85 * spd
	var crit_w := win * 0.30 * spd
	var super_w := win * 0.11 * spd
	_draw_zone_band(inner, IDEAL, graze_w, Color(GRAZE_ZONE.r, GRAZE_ZONE.g, GRAZE_ZONE.b, 0.22))
	_draw_zone_band(inner, IDEAL, good_w, Color(GOOD_ZONE.r, GOOD_ZONE.g, GOOD_ZONE.b, 0.36))
	_draw_zone_band(inner, IDEAL, crit_w, Color(CRIT_ZONE.r, CRIT_ZONE.g, CRIT_ZONE.b, 0.52))
	_draw_zone_band(inner, IDEAL, super_w, Color(1.0, 0.98, 0.88, 0.88))

	# 靶线 L 与主题标号（带深色描边，避免融进金色靶带）
	var lx := inner.position.x + inner.size.x * IDEAL
	draw_line(Vector2(lx, inner.position.y), Vector2(lx, inner.end.y), Color("fff3b0"), 2.5)
	var target_mark := String(attack_theme.get("target_mark", "L"))
	var zone_mark := String(attack_theme.get("zone_mark", "±ε"))
	draw_string_outline(font, Vector2(lx - 14.0, inner.position.y + 18.0), target_mark,
		HORIZONTAL_ALIGNMENT_CENTER, 28.0, 15, 3, Color("0b0f18"))
	draw_string(font, Vector2(lx - 14.0, inner.position.y + 18.0), target_mark,
		HORIZONTAL_ALIGNMENT_CENTER, 28.0, 15, Color("fff7d6"))
	draw_string_outline(font, Vector2(lx - 24.0, inner.end.y - 6.0), zone_mark,
		HORIZONTAL_ALIGNMENT_CENTER, 48.0, 13, 3, Color("0b0f18"))
	draw_string(font, Vector2(lx - 24.0, inner.end.y - 6.0), zone_mark,
		HORIZONTAL_ALIGNMENT_CENTER, 48.0, 13, Color("c8ffd4"))

	# 滑入中的竖条（带淡出尾迹，下一根高亮青白，后续排队条灰蓝）
	var next_i := _next_unjudged_index()
	for i in range(total):
		var bar: Dictionary = _attack_bars[i]
		if bool(bar["judged"]):
			continue
		var bx_norm := _bar_x(float(bar["target_time"]))
		if bx_norm < -0.04 or bx_norm > 1.04:
			continue
		var bx := inner.position.x + inner.size.x * bx_norm
		var is_next := i == next_i
		var bcol := BAR_ACTIVE if is_next else BAR_QUEUED
		var tail_w := 22.0 if is_next else 12.0
		var tail_x := bx
		var tail_end := minf(bx + tail_w, inner.end.x)
		if tail_end > tail_x:
			draw_rect(Rect2(tail_x, inner.position.y + 5.0, tail_end - tail_x, inner.size.y - 10.0),
				Color(bcol.r, bcol.g, bcol.b, 0.22 if is_next else 0.12), true)
		var bar_w := 6.0 if is_next else 4.0
		draw_rect(Rect2(bx - bar_w * 0.5, inner.position.y + 3.0, bar_w, inner.size.y - 6.0), bcol, true)
		if is_next:
			draw_rect(Rect2(bx - 1.5, inner.position.y + 3.0, 3.0, inner.size.y - 6.0), LIGHT, true)

	# 命中 / 漏拍光环与档位弹字
	for f in _hit_flashes:
		var t := clampf(float(f["age"]) / maxf(float(f["duration"]), 0.01), 0.0, 1.0)
		var alpha := 1.0 - t
		var col: Color = f["color"]
		var fx := inner.position.x + inner.size.x * float(f["x"])
		var expand := 5.0 + t * 22.0
		draw_rect(Rect2(fx - expand * 0.5, inner.position.y + 2.0, expand, inner.size.y - 4.0),
			Color(col.r, col.g, col.b, alpha * 0.35), true)
		var pop_pos := Vector2(fx - 40.0, mid_y + 6.0 - t * 14.0)
		draw_string_outline(font, pop_pos, String(f["label"]),
			HORIZONTAL_ALIGNMENT_CENTER, 80.0, 18, 4, Color(0.04, 0.06, 0.1, alpha))
		draw_string(font, pop_pos, String(f["label"]),
			HORIZONTAL_ALIGNMENT_CENTER, 80.0, 18, Color(col.r, col.g, col.b, alpha))

	# 第一个怪（int_face）暴算教学：接近黄区自动极慢放，并在轨道内明确高亮按键提示
	if _is_int_face_tutorial() and not _attack_done and _in_tutorial_slow_zone():
		var pulse_t := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
		var callout := "现在按 [空格 / 回车 / J / 左键]!"
		var cw := font.get_string_size(callout, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 18.0
		var ch := 26.0
		var cx := inner.end.x - cw - 10.0
		var cy := mid_y - ch * 0.5
		draw_rect(Rect2(cx, cy, cw, ch), Color(0.06, 0.08, 0.15, 0.94), true)
		draw_rect(Rect2(cx, cy, cw, ch), Color(1.0, 0.88, 0.36, 0.72 + 0.28 * pulse_t), false, 2.0)
		draw_string(font, Vector2(cx + 9.0, cy + 18.0), callout,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.96, 0.76, 1.0))

	# Row 3: 操作提示
	var rh := item_rect(3)
	var hint := String(attack_theme.get("hint", "标尺经过 [L] 时按确认键 / 左键"))
	if _is_int_face_tutorial() and not _attack_done:
		hint = "按 [空格 / 回车 / J / 左键] 击打（接近黄区自动慢放）"
	if _attack_done:
		hint = "结算完成 · 准确度 %d%%" % int(round(attack_accuracy() * 100.0))
	draw_string(font, rh.position + Vector2(4.0, rh.size.y * 0.5 + 6.0), hint,
		HORIZONTAL_ALIGNMENT_LEFT, rh.size.x - 8.0, 15, TEXT if _attack_done else Color("383838"))

func _draw_zone_band(inner: Rect2, center_norm: float, half_norm: float, col: Color) -> void:
	var x0 := clampf(center_norm - half_norm, 0.0, 1.0)
	var x1 := clampf(center_norm + half_norm, 0.0, 1.0)
	if x1 <= x0:
		return
	draw_rect(Rect2(
		inner.position.x + inner.size.x * x0,
		inner.position.y,
		inner.size.x * (x1 - x0),
		inner.size.y), col, true)

func _attack_result_text() -> String:
	if _attack_done:
		return "准确度 %d%%" % int(round(attack_accuracy() * 100.0))
	if _last_score >= 0.0:
		return "%s %d%%" % [_last_grade, int(round(_last_score * 100.0))]
	return "共 %d 段" % _attack_bars.size()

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
