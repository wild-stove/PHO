class_name Lv1KapitzaPad
extends TriggerArea
## CPhO 40 决 T2 偏心飞轮调频踏板（独立精绘 SVG 机械飞轮贴图：art/flywheel_up.svg / flywheel_down.svg）。
## 站立于踏板上即持续增减激振器频率 ω（连续可过头、无自动锁定、无系统弹窗）。

const TEX_UP := "res://art/flywheel_up.svg"
const TEX_DOWN := "res://art/flywheel_down.svg"

@export var direction: float = 1.0  # +1 升频，-1 降频
@export var adjust_rate: float = 10.0

var _tex: Texture2D = null
var _is_standing: bool = false
var _pulse: float = 0.0

func _ready() -> void:
	super._ready()
	z_index = 4
	var path := TEX_UP if direction > 0.0 else TEX_DOWN
	if ResourceLoader.exists(path):
		_tex = load(path) as Texture2D
	queue_redraw()

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_is_standing = false
	if GameState.top() == GameState.Mode.OVERWORLD:
		var p := get_tree().get_first_node_in_group("player") as Node2D
		if p != null and Rect2(global_position - size * 0.5, size).has_point(p.global_position):
			_is_standing = true
			_pulse += dt * 10.0
			var parent_n := get_parent()
			var lm := parent_n.get_node_or_null("InvertedLandmark") if parent_n != null else null
			if lm != null:
				var cur_w: float = float(lm.get("drive_omega"))
				lm.call("set_drive_omega", cur_w + direction * adjust_rate * dt)
	queue_redraw()

func _draw() -> void:
	var jitter := Vector2(sin(_pulse * 2.0) * 1.2, 0.0) if _is_standing else Vector2.ZERO
	if _tex != null:
		var dst := Rect2(Vector2(-32.0, -48.0) + jitter, Vector2(64.0, 80.0))
		draw_texture_rect(_tex, dst, false, Color(1.12, 1.12, 1.12, 1.0) if _is_standing else Color.WHITE)
	else:
		var r := Rect2(-size * 0.5, size)
		draw_rect(r, Color("#254a57") if _is_standing else Color("#1c2638"), true)
		draw_rect(r, Color("#5ef2e6") if _is_standing else Color("#7d90b3"), false, 2.0)
