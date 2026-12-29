class_name EndingRoad
extends TriggerArea
## 终局延伸之路（第 0 章击败融合体 -> 树消失后激活）：
##   - 树未消失时隐藏且不可触发；
##   - 树消失后从近到远延伸出一条发光字符路，走入触发第 0 章通关结语（复用 BattleLayer 剧情舞台）。

const BATTLE_GROUP := "battle_layer"

@export var story_id: String = "lv0_chapter_clear"

var _extend: float = 0.0
var _time: float = 0.0
var _triggered_once: bool = false

func _ready() -> void:
	super()
	add_to_group("ending_road")
	triggered.connect(_on_triggered)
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

func _on_triggered(_agent: Node) -> void:
	if not enabled or _triggered_once or _extend < 0.6:
		return
	var layer := get_tree().get_first_node_in_group(BATTLE_GROUP) as BattleLayer
	if layer == null:
		layer = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
	if layer == null:
		return
	_triggered_once = true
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
