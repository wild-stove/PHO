class_name StoryStage
extends Node2D
## 复用战斗框架（战场框 + 压暗幕布 + 奇点主角 + cmd.exe 字幕窗 + NpcVisual + VanishingField）的剧情演出舞台。
## 与战斗内吃 `#` 一致：所有可推进的剧情节拍均保留玩家奇点形象并由玩家走过去「吃掉」发光节点推进。
##   - lv0_sigma        : 根区 Σ 出场、台词与碎裂消散
##   - lv0_mid_teach    : 中层树冠 ∫ / ∂ 并排「累积 / 变化」非战斗文字演出
##   - lv0_fruit_fusion : 高层吃掉符号果实 -> ∫ 与 ∂ 两侧升起融合 -> 无缝转入融合体 BOSS 战
##   - lv0_fusion_outro : 融合体战后碎裂收尾（随后触发整棵树消失与开路）
##   - lv0_chapter_clear: 走上延伸之路后的第 0 章通关结语

signal finished(story_id: String, followup_battle: NPCDefinition)

const ARENA := Rect2(190.0, 140.0, 900.0, 460.0)
const PICKUP_HIT_RADIUS := 34.0

var active: bool = false
var story_id: String = ""
var followup_battle: NPCDefinition = null

var _dialogue: BattleDialogueWindow = null
var _avatar: BattleAvatar = null
var _shatter: VanishingField = null
var _actors: Dictionary = {} # key -> NpcVisual
var _beat: int = 0
var _beat_t: float = 0.0
var _auto_duration: float = 0.0
var _rng := RandomNumberGenerator.new()

## 吃掉即推进下一拍的发光节点
var _pickup_active: bool = false
var _pickup_pos: Vector2 = Vector2.ZERO
var _pickup_glyph: String = "▸"
var _pickup_color: Color = NpcVisual.COL_GOLD
var _pickup_arm_delay: float = 0.0

func _ready() -> void:
	visible = false
	_rng.randomize()
	_shatter = VanishingField.new()
	_shatter.name = "StoryShatter"
	_shatter.z_index = 2
	add_child(_shatter)

func start(
	p_story_id: String,
	dialogue: BattleDialogueWindow,
	avatar: BattleAvatar = null,
	p_followup: NPCDefinition = null
) -> void:
	stop()
	story_id = p_story_id
	followup_battle = p_followup
	_dialogue = dialogue
	_avatar = avatar
	active = true
	visible = true
	_beat = 0
	_beat_t = 0.0
	_enter_beat(0)
	queue_redraw()

func stop() -> void:
	active = false
	visible = false
	story_id = ""
	followup_battle = null
	_avatar = null
	_beat = 0
	_beat_t = 0.0
	_auto_duration = 0.0
	_pickup_active = false
	_pickup_arm_delay = 0.0
	for k in _actors.keys():
		var v: Node = _actors[k]
		if is_instance_valid(v):
			v.queue_free()
	_actors.clear()
	if _shatter != null:
		_shatter.reset()
	queue_redraw()

func _process(delta: float) -> void:
	if not active:
		return
	_beat_t += delta
	_step_beat_anim(delta)
	queue_redraw()

	if _pickup_active:
		if _pickup_arm_delay > 0.0:
			_pickup_arm_delay = maxf(_pickup_arm_delay - delta, 0.0)
		elif _avatar != null and _avatar.global_position.distance_to(_pickup_pos) <= PICKUP_HIT_RADIUS:
			_eat_pickup()
			return
	elif _auto_duration > 0.0 and _beat_t >= _auto_duration:
		_advance()

func _eat_pickup() -> void:
	var p := _pickup_pos
	var col := _pickup_color
	var g := _pickup_glyph
	_pickup_active = false
	_burst(p, [g, "·", "✦"], 14, col, 14.0, 125.0)
	_advance()

func _advance() -> void:
	_beat += 1
	_beat_t = 0.0
	_enter_beat(_beat)

func _finish_now() -> void:
	var sid := story_id
	var fb := followup_battle
	stop()
	finished.emit(sid, fb)

# ---------------------------------------------------------------- 角色、节点与碎裂辅助

func _spawn_actor(key: String, npc_id: String, pos: Vector2, sc: float = 1.15) -> NpcVisual:
	var v := NpcVisual.new()
	v.npc_id = npc_id
	v.scale_factor = sc
	v.battle_mode = false
	v.position = pos
	add_child(v)
	_actors[key] = v
	return v

func _set_pickup(pos: Vector2, glyph: String = "▸", col: Color = NpcVisual.COL_GOLD) -> void:
	_pickup_active = true
	_pickup_pos = pos
	_pickup_glyph = glyph
	_pickup_color = col
	_pickup_arm_delay = 0.28
	_auto_duration = 0.0

func _clear_pickup(auto_dur: float) -> void:
	_pickup_active = false
	_auto_duration = auto_dur

func _burst(center: Vector2, chars: Array, count: int, col: Color, spread: float = 46.0, speed: float = 155.0) -> void:
	if _shatter == null:
		return
	for i in range(count):
		var p = _shatter.acquire()
		p.ch = String(chars[i % chars.size()])
		p.color = col
		p.font_size = _rng.randi_range(16, 30)
		var ang := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(4.0, spread)
		p.pos = center + Vector2(cos(ang) * r, sin(ang) * r * 0.8)
		p.vel = Vector2(cos(ang), sin(ang) - 0.35).normalized() * _rng.randf_range(speed * 0.45, speed)
		p.lifetime = _rng.randf_range(0.95, 1.45)
		p.delay = _rng.randf_range(0.0, 0.16)
		p.seed_value = _rng.randi()

func _set_cmd(speaker: String, line: String) -> void:
	if _dialogue != null:
		_dialogue.set_line(line, speaker)

func _set_cmd_multi(entries: Array) -> void:
	if _dialogue != null:
		_dialogue.set_lines(entries)

# ---------------------------------------------------------------- 分场剧本

func _enter_beat(b: int) -> void:
	var c := ARENA.get_center()
	match story_id:
		"lv0_sigma":
			match b:
				0:
					_spawn_actor("sigma", "sigma", c + Vector2(0.0, -56.0), 1.30)
					_set_cmd("Σ", "我在终点等你。")
					_set_pickup(c + Vector2(0.0, 62.0), "Σ", NpcVisual.COL_GOLD)
				1:
					if _actors.has("sigma"):
						(_actors["sigma"] as CanvasItem).visible = false
					_burst(c + Vector2(0.0, -56.0), ["Σ", "n", "∞", "+", "a"], 56, NpcVisual.COL_GOLD, 64.0, 175.0)
					_set_cmd("Σ", "……")
					_clear_pickup(1.45)
				_:
					_finish_now()

		"lv0_mid_teach":
			match b:
				0:
					var vl := _spawn_actor("int", "int_face", c + Vector2(-210.0, -30.0), 1.12)
					_spawn_actor("part", "partial", c + Vector2(210.0, -30.0), 1.12)
					vl.trigger_ponder()
					_set_cmd("∫", "累积。")
					_set_pickup(c + Vector2(-210.0, 88.0), "∫", NpcVisual.COL_CYAN)
				1:
					if _actors.has("part"):
						(_actors["part"] as NpcVisual).trigger_ponder()
					_set_cmd("∂", "变化。")
					_set_pickup(c + Vector2(210.0, 88.0), "∂", NpcVisual.COL_ROSE)
				2:
					if _actors.has("int"):
						(_actors["int"] as NpcVisual).trigger_ponder()
					if _actors.has("part"):
						(_actors["part"] as NpcVisual).trigger_ponder()
					_set_cmd_multi([
						{"index": 0, "name": "∫", "text": "累积。", "ready": true, "active": true},
						{"index": 1, "name": "∂", "text": "变化。", "ready": true, "active": true},
					])
					_set_pickup(c + Vector2(0.0, 56.0), "↔", NpcVisual.COL_GOLD)
				3:
					for k in ["int", "part"]:
						if _actors.has(k):
							(_actors[k] as CanvasItem).visible = false
					_burst(c + Vector2(-210.0, -30.0), ["∫", "f", "d", "x", "F"], 34, NpcVisual.COL_CYAN, 50.0, 150.0)
					_burst(c + Vector2(210.0, -30.0), ["∂", "x", "y", "f", "/"], 34, NpcVisual.COL_ROSE, 50.0, 150.0)
					_clear_pickup(1.25)
				_:
					_finish_now()

		"lv0_fruit_fusion":
			match b:
				0:
					var fpos := c + Vector2(0.0, -48.0)
					_spawn_actor("fruit", "fruit", fpos, 1.25)
					_set_cmd("果实", "树冠顶端的符号果实微微脉动。")
					# 玩家直接操控奇点去吃掉果实本身！
					_set_pickup(fpos, "✦", NpcVisual.COL_GOLD)
				1:
					if _actors.has("fruit"):
						(_actors["fruit"] as CanvasItem).visible = false
					_burst(c + Vector2(0.0, -48.0), ["✦", "∫", "∂", "∮", "d", "x"], 48, NpcVisual.COL_GOLD, 42.0, 185.0)
					_spawn_actor("int", "int_face", c + Vector2(-300.0, 110.0), 1.05)
					_spawn_actor("part", "partial", c + Vector2(300.0, 110.0), 1.05)
					_set_cmd("∫∂", "……")
					_clear_pickup(1.30)
				2:
					for k in ["int", "part"]:
						if _actors.has(k):
							(_actors[k] as CanvasItem).visible = false
					var vf := _spawn_actor("fusion", "fusion", c + Vector2(0.0, -48.0), 1.15)
					vf.trigger_ponder()
					_burst(c + Vector2(0.0, -48.0), ["∫", "∂", "d", "x", "ω"], 32, NpcVisual.COL_CYAN, 36.0, 130.0)
					_set_cmd("∫∂融合体", "你摘下了它。")
					_set_pickup(c + Vector2(-130.0, 86.0), "▸", NpcVisual.COL_GOLD)
				3:
					_set_cmd("∫∂融合体", "现在，你面对完整的我们。")
					_set_pickup(c + Vector2(130.0, 86.0), "#", NpcVisual.COL_GOLD)
				_:
					_finish_now()

		"lv0_fusion_outro":
			match b:
				0:
					var vf := _spawn_actor("fusion", "fusion", c + Vector2(0.0, -48.0), 1.15)
					vf.trigger_ponder()
					_set_cmd("∫∂融合体", "你懂了。")
					_set_pickup(c + Vector2(0.0, 74.0), "✦", NpcVisual.COL_GOLD)
				1:
					if _actors.has("fusion"):
						(_actors["fusion"] as CanvasItem).visible = false
					_burst(c + Vector2(0.0, -48.0), ["∫", "∂", "f", "ω", "e", "d", "x", "∞"], 76, NpcVisual.COL_GOLD, 72.0, 210.0)
					_burst(c + Vector2(0.0, -48.0), ["∫", "∂", "i", "π"], 40, NpcVisual.COL_CYAN, 64.0, 180.0)
					_clear_pickup(1.55)
				_:
					_finish_now()

		"lv0_chapter_clear":
			match b:
				0:
					_set_cmd("观测终端", "整棵高树已化作散落的符号，前方延伸出一条新的路。")
					_set_pickup(c + Vector2(0.0, 42.0), "▸", NpcVisual.COL_CYAN)
				1:
					_set_cmd("观测终端", "[第 0 章「高树」完]  沿路抵达 ✦ 返回主界面。")
					_set_pickup(Vector2(c.x, ARENA.position.y + 110.0), "✦", NpcVisual.COL_GOLD)
				_:
					_finish_now()

		_:
			_finish_now()

func _step_beat_anim(_delta: float) -> void:
	var c := ARENA.get_center()
	if story_id == "lv0_fruit_fusion" and _beat == 1:
		var t := clampf(_beat_t / 1.15, 0.0, 1.0)
		var ease_t := t * t * (3.0 - 2.0 * t)
		if _actors.has("int"):
			(_actors["int"] as Node2D).position = (c + Vector2(-300.0, 110.0)).lerp(c + Vector2(-36.0, -48.0), ease_t)
		if _actors.has("part"):
			(_actors["part"] as Node2D).position = (c + Vector2(300.0, 110.0)).lerp(c + Vector2(36.0, -48.0), ease_t)

func _draw() -> void:
	if not active:
		return
	var c := ARENA.get_center()
	var f := NpcVisual._font()

	# 中层教学：绘制「累积 / 变化 / 互逆」符号演出线
	if story_id == "lv0_mid_teach":
		if _beat == 0:
			for k in range(6):
				var p := fmod(_beat_t * 0.7 + float(k) * 0.167, 1.0)
				var ang := float(k) * TAU / 6.0 + _beat_t * 0.4
				var pos := (c + Vector2(-210.0, -30.0)) + Vector2(cos(ang), sin(ang)) * (130.0 * (1.0 - p))
				draw_string(f, pos, "dx", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.37, 0.95, 0.90, p * 0.85))
		elif _beat == 1:
			for k in range(6):
				var p := fmod(_beat_t * 0.8 + float(k) * 0.167, 1.0)
				var ang := float(k) * TAU / 6.0 - _beat_t * 0.5
				var pos := (c + Vector2(210.0, -30.0)) + Vector2(cos(ang), sin(ang)) * (24.0 + 115.0 * p)
				draw_string(f, pos, "∂", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.83, 0.52, 0.65, (1.0 - p) * 0.9))
		elif _beat == 2:
			var left := c + Vector2(-135.0, -30.0)
			var right := c + Vector2(135.0, -30.0)
			var prev := left
			for i in range(1, 25):
				var u := float(i) / 24.0
				var pt := left.lerp(right, u) + Vector2(0.0, sin(u * TAU * 2.0 - _beat_t * 4.5) * 14.0)
				draw_line(prev, pt, Color(1.0, 0.80, 0.34, 0.72), 2.0)
				prev = pt
			var tag := "∫  ↔  ∂"
			var tw := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(f, Vector2(c.x - tw * 0.5, c.y - 66.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, NpcVisual.COL_GOLD)

	# 第 0 章通关：绘制向远方延伸的透视字符路
	elif story_id == "lv0_chapter_clear":
		var horizon := Vector2(c.x, ARENA.position.y + 110.0)
		var base_l := Vector2(ARENA.position.x + 150.0, ARENA.end.y - 26.0)
		var base_r := Vector2(ARENA.end.x - 150.0, ARENA.end.y - 26.0)
		draw_line(horizon, base_l, Color(0.37, 0.95, 0.90, 0.75), 2.0)
		draw_line(horizon, base_r, Color(0.37, 0.95, 0.90, 0.75), 2.0)
		for row in range(1, 10):
			var u := pow(float(row) / 10.0, 1.5)
			var y := lerpf(horizon.y, base_l.y, u)
			var xl := lerpf(horizon.x, base_l.x, u)
			var xr := lerpf(horizon.x, base_r.x, u)
			draw_line(Vector2(xl, y), Vector2(xr, y), Color(1.0, 0.80, 0.34, 0.25 + 0.5 * u), 1.5)

	# 绘制可吃掉的推进节点（与战斗内 # 拾取圆环同源视觉语言）
	if _pickup_active:
		# 果实节点直接由 NpcVisual("fruit") 呈现本体，只叠加外围脉冲拾取提示环
		var pulse := 0.5 + 0.5 * sin(_beat_t * 5.0)
		var ripple := fmod(_beat_t * 1.1, 1.0)
		var col := _pickup_color
		draw_arc(_pickup_pos, 22.0 + ripple * 22.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, (1.0 - ripple) * 0.55), 1.6)
		if not (story_id == "lv0_fruit_fusion" and _beat == 0):
			draw_circle(_pickup_pos, 18.0 + pulse * 2.0, Color(col.r, col.g, col.b, 0.16))
			draw_circle(_pickup_pos, 15.0, Color(0.05, 0.06, 0.12, 0.92))
			draw_arc(_pickup_pos, 15.0, 0.0, TAU, 28, col, 2.0)
			var gw := f.get_string_size(_pickup_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(f, Vector2(_pickup_pos.x - gw * 0.5, _pickup_pos.y + 6.5),
				_pickup_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
