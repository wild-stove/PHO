class_name EndingRoad
extends TriggerArea
## 终局离章之门（第 0 章击败融合体后激活）：
##   - 未击败融合体前隐藏且不可触发；
##   - 击败后在树顶亮起延伸光路，树体保持完整可自由返回；
##   - 走近并按 [E] 主动触发第 0 章通关结语（不再一碰就强制离章）。

const BATTLE_GROUP := "battle_layer"
const CLEAR_DONE_KEY := "lv0_chapter_clear_done"

@export var story_id: String = "lv0_chapter_clear"
@export var target_map: String = "lv1_entry"
@export var target_spawn: String = "start"
@export var interact_hint: String = "[E] 离开第 0 章"
@export var repeat_hint: String = "[E] 前往下一章"

var _extend: float = 0.0
var _time: float = 0.0
var _triggered_once: bool = false

func _ready() -> void:
	super()
	add_to_group("ending_road")
	if Scenery.is_gone():
		_extend = 1.0
		enabled = true
		visible = true
	else:
		_extend = 0.0
		enabled = false
		visible = false
	queue_redraw()

func activate_road() -> void:
	visible = true
	enabled = true
	_extend = 0.05
	_triggered_once = false
	queue_redraw()

func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	_time += delta
	if _extend < 1.0:
		_extend = minf(_extend + delta * 0.65, 1.0)
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not enabled or _triggered_once or _extend < 0.6:
		return
	if inside_count() <= 0:
		return
	if GameState.has_mode(GameState.Mode.BATTLE) or GameState.has_mode(GameState.Mode.MENU):
		return
	var pressed := event.is_action_pressed("interact")
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		pressed = k.pressed and not k.echo and k.keycode == KEY_E
	if not pressed:
		return
	_triggered_once = true
	get_viewport().set_input_as_handled()
	# 离开剧情只触发一次；之后再次按 [E] 直接传送到下一章入口
	if Progress.count(CLEAR_DONE_KEY) > 0:
		var mm := get_tree().get_first_node_in_group("map_manager")
		if mm != null and mm.has_method("goto"):
			mm.call("goto", target_map, target_spawn, null, 0.55)
			return
	var layer := get_tree().get_first_node_in_group(BATTLE_GROUP) as BattleLayer
	if layer == null:
		layer = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
	if layer == null:
		return
	Progress.bump(CLEAR_DONE_KEY)
	layer.start_story(story_id)

func _draw() -> void:
	if not visible or _extend <= 0.01:
		return
	var f := NpcVisual._font()
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	var span := 150.0 * _extend
	# 发光延伸字符路（向上/远方延展）
	var base_l := Vector2(-44.0, 44.0)
	var base_r := Vector2(44.0, 44.0)
	var far_l := Vector2(-12.0, 44.0 - span)
	var far_r := Vector2(12.0, 44.0 - span)
	draw_line(base_l, far_l, Color(0.37, 0.95, 0.90, 0.85), 2.0)
	draw_line(base_r, far_r, Color(0.37, 0.95, 0.90, 0.85), 2.0)
	var rungs := 6
	for i in range(1, rungs + 1):
		var u := float(i) / float(rungs)
		var l := base_l.lerp(far_l, u)
		var r := base_r.lerp(far_r, u)
		draw_line(l, r, Color(1.0, 0.80, 0.34, (0.30 + 0.50 * (1.0 - u)) * _extend), 1.5)
	if _extend > 0.7:
		draw_string(f, Vector2(-10.0, 36.0 - span), "✦", HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
			Color(1.0, 0.80, 0.34, 0.65 + 0.35 * pulse))
	# 玩家走近时显示 [E] 提示条
	if inside_count() > 0 and _extend >= 0.6:
		var bw := 132.0
		var bh := 24.0
		var bx := -bw * 0.5
		var by := -54.0 - 4.0 * pulse
		draw_rect(Rect2(bx, by, bw, bh), Color(0.05, 0.08, 0.14, 0.88), true)
		draw_rect(Rect2(bx, by, bw, bh), Color(0.37, 0.95, 0.90, 0.92), false, 1.5)
		var hint_txt := repeat_hint if Progress.count(CLEAR_DONE_KEY) > 0 else interact_hint
		draw_string(f, Vector2(bx + 10.0, by + 17.0), hint_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(0.95, 0.98, 1.0, 1.0))
