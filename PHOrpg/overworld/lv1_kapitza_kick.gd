class_name Lv1KapitzaKick
extends InspectPoint
## CPhO 40 决 T2「起摆杠杆」（独立精绘 SVG 机械拨杆贴图：art/kapitza_lever.svg）。
## 拉动杠杆将细杆从底部向上摆起后松手：仅当 ω > ω_c 时细杆能稳稳倒立并升起北方悬桥。

const TEX_LEVER := "res://art/kapitza_lever.svg"

var _tex: Texture2D = null
var _recoil: float = 0.0

func _ready() -> void:
	super._ready()
	z_index = 4
	if ResourceLoader.exists(TEX_LEVER):
		_tex = load(TEX_LEVER) as Texture2D
	queue_redraw()

func _process(delta: float) -> void:
	super(delta)
	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - delta * 3.0)
		queue_redraw()

func kick() -> Dictionary:
	_recoil = 1.0
	var parent_n := get_parent()
	var lm := parent_n.get_node_or_null("InvertedLandmark") if parent_n != null else null
	if lm == null:
		return {"above_critical": false}
	var res: Dictionary = lm.call("kick_rod")
	var ok := bool(res.get("above_critical", false))
	if is_inside_tree():
		var am := get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "lv1_lever_up" if ok else "lv1_striker_miss", -5.0)
	if ok:
		lines = PackedStringArray(["* 底座抖得够快了。细杆倒立着稳住，北边的桥升了起来。"])
	else:
		lines = PackedStringArray(["* 抖得不够快。细杆晃了晃，倒回了下面。"])
	queue_redraw()
	return res

func _activate() -> void:
	kick()
	super._activate()

func _draw() -> void:
	if _tex != null:
		var tilt := -_recoil * 4.0
		draw_texture_rect(_tex, Rect2(Vector2(-32.0 + tilt, -46.0), Vector2(64.0, 80.0)), false)
	if inside_count() > 0 and enabled:
		var f := NpcVisual._font()
		var w := f.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var pill := Rect2(-w * 0.5 - 8.0, -72.0, w + 16.0, 22.0)
		draw_rect(pill, Color(0.07, 0.11, 0.19, 0.92), true)
		draw_rect(pill, Color("#5ef2e6"), false, 1.4)
		draw_string(f, Vector2(-w * 0.5, -56.0), prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffffff"))
