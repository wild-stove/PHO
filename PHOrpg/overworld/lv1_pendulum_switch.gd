class_name Lv1PendulumSwitch
extends TriggerArea
## 41 复 T1「站立式双绞盘连续调谐」机关：
## - 使用真实 SVG 铸铁黄铜绞盘贴图（art/winch_short.svg / art/winch_long.svg）；
## - 主角站在 - / + 踏板上即持续收短/放长摆臂 l（0.42..1.62），站太久会调过头重新失谐！
## - 必须在摆长落入 l ≈ g/ω² 反相吸振谷时及时走下踏板停住，若调过头需改踩另一侧绞盘回拉。

const SOLVED_KEY := "lv1_t1_tuned"
const TEX_SHORT := "res://art/winch_short.svg"
const TEX_LONG := "res://art/winch_long.svg"

## 每秒摆长调整速率（负=收短，正=放长）
@export var adjust_rate: float = 0.28

var _tex: Texture2D = null
var _active_time: float = 0.0
var _pulse: float = 0.0

func _ready() -> void:
	super()
	z_index = 4
	var path := TEX_SHORT if adjust_rate < 0.0 else TEX_LONG
	if ResourceLoader.exists(path):
		_tex = load(path) as Texture2D
	call_deferred("_sync_from_progress")
	queue_redraw()

func _sync_from_progress() -> void:
	if Progress.count(SOLVED_KEY) > 0:
		var damper := get_parent().get_node_or_null("DamperLandmark") if get_parent() != null else null
		if damper != null and damper.has_method("set_pendulum_length"):
			damper.call("set_pendulum_length", 1.0)

## 推进一帧连续调谐（不自动锁死，站太久允许调过头！）
func step_adjust(delta: float) -> Dictionary:
	var parent_n := get_parent()
	var damper := parent_n.get_node_or_null("DamperLandmark") if parent_n != null else null
	if damper == null:
		return {"length": 1.0, "tuned": false}
	var was_tuned := bool(damper.call("is_tuned"))
	var old_l := float(damper.get("pendulum_length"))
	var new_l := clampf(old_l + adjust_rate * delta, 0.42, 1.62)
	damper.call("set_pendulum_length", new_l)
	var tuned := bool(damper.call("is_tuned"))
	if tuned and not was_tuned:
		if Progress.count(SOLVED_KEY) == 0:
			Progress.bump(SOLVED_KEY)
	elif was_tuned and not tuned:
		# 调过头离开吸振谷：清除已调谐标记，东侧强风恢复！
		Progress.reach.erase(SOLVED_KEY)
	return {"length": new_l, "tuned": tuned}

func _process(delta: float) -> void:
	super(delta)
	_pulse += delta
	var standing := (inside_count() > 0 and GameState.top() == GameState.Mode.OVERWORLD)
	if standing:
		_active_time += delta
		step_adjust(delta)
		queue_redraw()
	elif _active_time > 0.0:
		_active_time = 0.0
		queue_redraw()

func _draw() -> void:
	var standing := inside_count() > 0
	var parent_n := get_parent()
	var damper := parent_n.get_node_or_null("DamperLandmark") if parent_n != null else null
	var tuned := (damper != null and bool(damper.call("is_tuned")))

	var pad := Rect2(-size * 0.5, size)
	var pad_col := Color("#f0b43c") if standing else Color(0.55, 0.65, 0.82, 0.45)
	draw_rect(pad, Color(pad_col.r, pad_col.g, pad_col.b, 0.18 if standing else 0.07), true)
	draw_rect(pad, pad_col, false, 2.0 if standing else 1.2)

	var vib := Vector2(sin(_active_time * 38.0) * 1.2, 0.0) if standing else Vector2.ZERO
	if _tex != null:
		draw_texture_rect(_tex, Rect2(-28.0 + vib.x, -56.0 + vib.y, 56.0, 70.0), false)
