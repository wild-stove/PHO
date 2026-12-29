class_name StoryTrigger
extends TriggerArea
## 大世界剧情触发点（复用 BattleLayer 的 StoryStage 演出）：
##   - 走近自动触发（Σ 出场、中层 ∫/∂ 并排教学）
##   - 按 [E] 交互触发（高层摘取果实 -> 无缝转入融合体大 BOSS 战）

const INTERACT := "interact"
const BATTLE_GROUP := "battle_layer"

@export var story_id: String = ""
## 全局完成标记（写入 Progress.reach，用于一次性剧情节点）
@export var done_key: String = ""
## 大世界视觉形象：sigma / fruit / teach_pair / 其他 NpcVisual id
@export var visual_id: String = ""
@export var visual_scale: float = 0.72
@export var require_interact: bool = false
@export var interact_hint: String = "[E] 交互"
## 演出结束后无缝接上的战斗（如摘取果实 -> 融合体）
@export var followup_battle: NPCDefinition = null

var _visuals: Array[NpcVisual] = []
var _gate := InputGate.new()
var _busy: bool = false

func _ready() -> void:
	super()
	_gate.reset([INTERACT])
	_build_visual()
	triggered.connect(_on_triggered)
	sync_from_progress()

func is_done() -> bool:
	if done_key != "" and Progress.count(done_key) > 0:
		return true
	if followup_battle != null and followup_battle.id != "" and Progress.is_resolved(followup_battle.id):
		return true
	return false

func sync_from_progress() -> void:
	var done := is_done()
	enabled = not done
	visible = not done
	queue_redraw()

func _build_visual() -> void:
	for v in _visuals:
		if is_instance_valid(v):
			v.queue_free()
	_visuals.clear()
	if visual_id == "":
		return
	if visual_id == "teach_pair":
		var va := NpcVisual.new()
		va.npc_id = "int_face"
		va.scale_factor = visual_scale * 0.82
		va.position = Vector2(-34.0, -24.0)
		add_child(va)
		var vb := NpcVisual.new()
		vb.npc_id = "partial"
		vb.scale_factor = visual_scale * 0.82
		vb.position = Vector2(34.0, -24.0)
		add_child(vb)
		_visuals = [va, vb]
	else:
		var v := NpcVisual.new()
		v.npc_id = visual_id
		v.scale_factor = visual_scale
		v.position = Vector2(0.0, -22.0)
		add_child(v)
		_visuals = [v]

func _process(delta: float) -> void:
	super(delta)
	if enabled and is_done():
		sync_from_progress()
		return
	if not enabled or _busy:
		return
	if require_interact:
		queue_redraw()
		if inside_count() <= 0:
			_gate.tick(INTERACT, false)
			return
		if _gate.pressed_edge(INTERACT):
			_launch()

func _on_triggered(_agent: Node) -> void:
	if require_interact or _busy or is_done():
		return
	_launch()

func _find_battle_layer() -> BattleLayer:
	var layer := get_tree().get_first_node_in_group(BATTLE_GROUP) as BattleLayer
	if layer == null:
		layer = get_tree().root.find_child("BattleLayer", true, false) as BattleLayer
	return layer

func _launch() -> void:
	if _busy or story_id == "":
		return
	var layer := _find_battle_layer()
	if layer == null:
		push_warning("StoryTrigger: 找不到 BattleLayer 节点")
		return
	_busy = true
	if not layer.story_finished.is_connected(_on_story_finished):
		layer.story_finished.connect(_on_story_finished, CONNECT_ONE_SHOT)
	if not layer.start_story(story_id, followup_battle):
		_busy = false

func _on_story_finished(sid: String) -> void:
	if sid != story_id:
		return
	_busy = false
	if done_key != "" and Progress.count(done_key) <= 0:
		Progress.bump(done_key)
	sync_from_progress()

func _draw() -> void:
	if not visible or not require_interact or inside_count() <= 0:
		return
	var f := NpcVisual._font()
	var w := f.get_string_size(interact_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var box := Rect2(-w * 0.5 - 8.0, 22.0, w + 16.0, 22.0)
	draw_rect(box, Color(0.04, 0.06, 0.14, 0.88), true)
	draw_rect(box, NpcVisual.COL_GOLD, false, 1.5)
	draw_string(f, Vector2(-w * 0.5, 37.0), interact_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, NpcVisual.COL_GOLD)
