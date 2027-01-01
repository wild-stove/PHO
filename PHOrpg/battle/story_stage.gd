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
		"lv0_int_face_tutorial":
			match b:
				0:
					_spawn_actor("int", "int_face", c + Vector2(0.0, -56.0), 1.15)
					_set_cmd("C:\\> help", "暴算：按节拍直接求解 | 寻思：停下来和它对话，摸清它的意思")
					_set_pickup(c + Vector2(-110.0, 68.0), "▸", NpcVisual.COL_CYAN)
				1:
					_set_cmd("C:\\> help", "回忆：使用碎片或换上函数 | 理解：摸清之后即可收束结束")
					_set_pickup(c + Vector2(110.0, 68.0), "#", NpcVisual.COL_GOLD)
				_:
					_finish_now()

		"lv0_lim_pre":
			match b:
				0:
					_spawn_actor("lim", "lim", c + Vector2(0.0, -56.0), 1.15)
					_set_cmd("旁白", "* lim 朝你飘了过来。停在你面前，只差一点点。")
					_set_pickup(c + Vector2(-100.0, 68.0), "▸", NpcVisual.COL_CYAN)
				1:
					_set_cmd("旁白", "* 它没有碰到你。它永远不会碰到你。")
					_set_pickup(c + Vector2(100.0, 68.0), "#", NpcVisual.COL_GOLD)
				_:
					_finish_now()

		"lv0_i_pre":
			match b:
				0:
					_spawn_actor("i", "i", c + Vector2(0.0, -56.0), 1.15)
					_set_cmd("旁白", "* 一个斜体的 i 绕着树干转了一圈。")
					_set_pickup(c + Vector2(-100.0, 68.0), "▸", NpcVisual.COL_CYAN)
				1:
					_set_cmd("旁白", "* 转回来的时候，你看到的好像是另一个它。")
					_set_pickup(c + Vector2(100.0, 68.0), "#", NpcVisual.COL_GOLD)
				_:
					_finish_now()

		"lv1_noether_finale":
			match b:
				0:
					_spawn_actor("noether", "noether", c + Vector2(0.0, -58.0), 1.35)
					_set_cmd("诺特定理", "你一路上没丢掉的东西，都是我留下的。")
					_set_pickup(c + Vector2(0.0, 82.0), "#", NpcVisual.COL_IVORY)
				_:
					_finish_now()

		"lv1_fake_a_intro":
			match b:
				0:
					_spawn_actor("fake_a", "fake_a", c + Vector2(0.0, -54.0), 1.25)
					_set_cmd("旁白", "* a 从圆心浮了出来。它找不到能推的东西，轮廓越来越模糊。")
					_set_pickup(c + Vector2(0.0, 86.0), "#", NpcVisual.COL_VIO)
				_:
					_finish_now()

		"lv1_fake_a_outro":
			match b:
				0:
					_burst(c + Vector2(0.0, -54.0), ["a", "→", "·"], 32, NpcVisual.COL_VIO, 58.0, 165.0)
					_spawn_actor("sigma", "sigma", c + Vector2(0.0, -56.0), 1.30)
					_set_cmd("Σ", "……你来了。")
					_set_pickup(c + Vector2(-110.0, 74.0), "▸", NpcVisual.COL_GOLD)
				1:
					_set_cmd("Σ", "从另一条路。没有力推着，也走到了终点。")
					_set_pickup(c + Vector2(110.0, 74.0), "▸", NpcVisual.COL_GOLD)
				2:
					_set_cmd("Σ", "下一个地方，我们再见。")
					_burst(c + Vector2(0.0, -56.0), ["Σ", "·", "✦"], 28, NpcVisual.COL_GOLD, 54.0, 160.0)
					if _actors.has("sigma") and is_instance_valid(_actors["sigma"]):
						(_actors["sigma"] as Node).queue_free()
						_actors.erase("sigma")
					_clear_pickup(1.5)
				_:
					_finish_now()

		"lv1_chapter_clear_main":
			match b:
				0:
					_set_cmd("旁白", "* 方形的门在身后合上。你已经不是进来时的那个状态了。")
					_set_pickup(c + Vector2(0.0, 74.0), "▸", NpcVisual.COL_GOLD)
				1:
					_set_cmd("旁白", "前方：一个越走越乱的地方。")
					_clear_pickup(2.0)
				_:
					_finish_now()

		"lv1_chapter_clear_hidden":
			match b:
				0:
					_set_cmd("旁白", "* 圆心的光暗了下去。一路上守恒的东西，一样也没少。")
					_set_pickup(c + Vector2(0.0, 74.0), "▸", NpcVisual.COL_CYAN)
				1:
					_set_cmd("旁白", "前方：一个越走越乱的地方。")
					_clear_pickup(2.0)
				_:
					_finish_now()

		"lv0_sigma":
			match b:
				0:
					_spawn_actor("sigma", "sigma", c + Vector2(0.0, -56.0), 1.30)
					_set_cmd("Σ", Progress.format_text("……{name}。你醒了。"))
					_set_pickup(c + Vector2(-110.0, 68.0), "▸", NpcVisual.COL_GOLD)
				1:
					_set_cmd("Σ", "这棵树上的每一个符号，都会告诉你它是做什么的。")
					_set_pickup(c + Vector2(110.0, 68.0), "▸", NpcVisual.COL_GOLD)
				2:
					_set_cmd("Σ", "上面有一个 ∫。它和我一样，做的是累积。")
					_set_pickup(c + Vector2(-110.0, 68.0), "∫", NpcVisual.COL_CYAN)
				3:
					_set_cmd("Σ", "它一点一点地加。我一项一项地加。")
					_set_pickup(c + Vector2(110.0, 68.0), "Σ", NpcVisual.COL_GOLD)
				4:
					_set_cmd("Σ", "到最后，谁更接近真实——我不保证。")
					_set_pickup(c + Vector2(0.0, 74.0), "▸", NpcVisual.COL_GOLD)
				5:
					_set_cmd("Σ", "我在终点等你。")
					_set_pickup(c + Vector2(0.0, 56.0), "Σ", NpcVisual.COL_GOLD)
				6:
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
					_set_cmd("∫", "我把很多很小的东西，加成一个整体。")
					_set_pickup(c + Vector2(-120.0, 88.0), "▸", NpcVisual.COL_CYAN)
				2:
					if _actors.has("part"):
						(_actors["part"] as NpcVisual).trigger_ponder()
					_set_cmd("∂", "变化。")
					_set_pickup(c + Vector2(210.0, 88.0), "∂", NpcVisual.COL_ROSE)
				3:
					_set_cmd("∂", "我把一个整体，拆成很多很小的变化。")
					_set_pickup(c + Vector2(120.0, 88.0), "▸", NpcVisual.COL_ROSE)
				4:
					if _actors.has("int"):
						(_actors["int"] as NpcVisual).trigger_ponder()
					_set_cmd("∫", "它拆开的，我能拼回去。")
					_set_pickup(c + Vector2(-60.0, 68.0), "↔", NpcVisual.COL_GOLD)
				5:
					if _actors.has("part"):
						(_actors["part"] as NpcVisual).trigger_ponder()
					_set_cmd("∂", "它拼起来的，我能拆开。")
					_set_pickup(c + Vector2(60.0, 68.0), "↔", NpcVisual.COL_GOLD)
				6:
					_set_cmd("∫", "……只是每次拼回去，都差一个常数。")
					_set_pickup(c + Vector2(-90.0, 72.0), "C", NpcVisual.COL_CYAN)
				7:
					_set_cmd("∂", "常数，我看不见。")
					_set_pickup(c + Vector2(90.0, 72.0), "▸", NpcVisual.COL_ROSE)
				8:
					for k in ["int", "part"]:
						if _actors.has(k):
							(_actors[k] as CanvasItem).visible = false
					_burst(c + Vector2(-210.0, -30.0), ["∫", "f", "d", "x", "F"], 34, NpcVisual.COL_CYAN, 50.0, 150.0)
					_burst(c + Vector2(210.0, -30.0), ["∂", "x", "y", "f", "/"], 34, NpcVisual.COL_ROSE, 50.0, 150.0)
					_set_cmd("旁白", "* 两个符号一起散开，飘向更高的地方。")
					_clear_pickup(1.55)
				_:
					_finish_now()

		"lv0_fruit_fusion":
			match b:
				0:
					var fpos := c + Vector2(0.0, -48.0)
					_spawn_actor("fruit", "fruit", fpos, 1.25)
					_set_cmd("旁白", "* 树冠顶端，结着一颗果实。")
					_set_pickup(c + Vector2(0.0, 74.0), "▸", NpcVisual.COL_GOLD)
				1:
					var fpos := c + Vector2(0.0, -48.0)
					_set_cmd("旁白", "* 形状像一颗苹果。表面刻着 F(b) − F(a)。")
					# 玩家直接操控奇点去吃掉果实本身！
					_set_pickup(fpos, "✦", NpcVisual.COL_GOLD)
				2:
					if _actors.has("fruit"):
						(_actors["fruit"] as CanvasItem).visible = false
					_burst(c + Vector2(0.0, -48.0), ["✦", "∫", "∂", "∮", "d", "x"], 48, NpcVisual.COL_GOLD, 42.0, 185.0)
					_spawn_actor("int", "int_face", c + Vector2(-300.0, 110.0), 1.05)
					_spawn_actor("part", "partial", c + Vector2(300.0, 110.0), 1.05)
					_set_cmd("∫", "那是我们一起结出来的。")
					_clear_pickup(1.35)
				3:
					for k in ["int", "part"]:
						if _actors.has(k):
							(_actors[k] as CanvasItem).visible = false
					var vf := _spawn_actor("fusion", "fusion", c + Vector2(0.0, -48.0), 1.15)
					vf.trigger_ponder()
					_burst(c + Vector2(0.0, -48.0), ["∫", "∂", "d", "x", "ω"], 32, NpcVisual.COL_CYAN, 36.0, 130.0)
					_set_cmd("∂", "从变化，到累积。从 a，到 b。")
					_set_pickup(c + Vector2(-130.0, 86.0), "▸", NpcVisual.COL_GOLD)
				4:
					_set_cmd("∫∂融合体", "你摘下了它。")
					_set_pickup(c + Vector2(0.0, 86.0), "▸", NpcVisual.COL_GOLD)
				5:
					_set_cmd("∫∂融合体", "现在，你面对完整的我们。")
					_set_pickup(c + Vector2(130.0, 86.0), "#", NpcVisual.COL_GOLD)
				_:
					_finish_now()

		"lv0_fusion_outro":
			var understood_win := Progress.resolution_of("fusion") == Progress.Resolution.UNDERSTOOD
			match b:
				0:
					var vf := _spawn_actor("fusion", "fusion", c + Vector2(0.0, -48.0), 1.15)
					vf.trigger_ponder()
					_set_cmd("∫∂融合体", "你懂了。" if understood_win else "……你算出来了。")
					_set_pickup(c + Vector2(-110.0, 74.0), "▸", NpcVisual.COL_GOLD)
				1:
					_set_cmd("∫", "不是会算。是懂了。" if understood_win else "答案是对的。")
					_set_pickup(c + Vector2(110.0, 74.0), "▸", NpcVisual.COL_CYAN)
				2:
					_set_cmd("∂", "这棵树，就是我们的定义域。你随时可以回来。" if understood_win else "从 a 到 b，没有误差。")
					_set_pickup(c + Vector2(-110.0, 74.0), "▸", NpcVisual.COL_ROSE)
				3:
					_set_cmd("∫∂融合体", "顶上有一条路。去吧。")
					_set_pickup(c + Vector2(0.0, 74.0), "✦", NpcVisual.COL_GOLD)
				4:
					if _actors.has("fusion"):
						(_actors["fusion"] as CanvasItem).visible = false
					_burst(c + Vector2(0.0, -48.0), ["∫", "∂", "f", "ω", "e", "d", "x", "∞"], 76, NpcVisual.COL_GOLD, 72.0, 210.0)
					_burst(c + Vector2(0.0, -48.0), ["∫", "∂", "i", "π"], 40, NpcVisual.COL_CYAN, 64.0, 180.0)
					_set_cmd("旁白",
						"* 融合体分成 ∫ 和 ∂，慢慢沉进树里。树冠顶端，有什么亮了起来。" if understood_win else
						"* 融合体碎成很多个 dx，落进树叶里。树冠顶端，有什么亮了起来。")
					_clear_pickup(1.85)
				_:
					_finish_now()

		"lv0_chapter_clear":
			match b:
				0:
					_set_cmd("旁白", "* 你站在高树的最高处。")
					_set_pickup(c + Vector2(-120.0, 74.0), "▸", NpcVisual.COL_CYAN)
				1:
					_set_cmd("旁白", "* 往下看，是你爬过的每一层。")
					_set_pickup(c + Vector2(120.0, 74.0), "▸", NpcVisual.COL_CYAN)
				2:
					var u_n := Progress.resolution_events_of(Progress.Resolution.UNDERSTOOD).size()
					var d_n := Progress.resolution_events_of(Progress.Resolution.DEFEATED).size()
					var route_line := "* 有些符号，你停下来看了看。有些，你直接算了过去。"
					if u_n > d_n + 1:
						route_line = "* 你把一路上的符号都琢磨了一遍。"
					elif d_n > u_n + 1:
						route_line = "* 你把一路上的题目都算穿了。"
					_set_cmd("旁白", route_line)
					_set_pickup(c + Vector2(-105.0, 22.0), "▸", NpcVisual.COL_GOLD)
				3:
					_set_cmd("旁白", "* 很远的地方，有什么在一项一项地累加。")
					_set_pickup(c + Vector2(105.0, 22.0), "Σ", NpcVisual.COL_GOLD)
				4:
					_set_cmd("观测终端", "[ 第 0 章　高树　完 ]")
					_set_pickup(Vector2(c.x - 95.0, ARENA.position.y + 132.0), "▸", NpcVisual.COL_GOLD)
				5:
					_set_cmd("观测终端", "前方：一个总想保持原状的地方。")
					_set_pickup(Vector2(c.x + 95.0, ARENA.position.y + 104.0), "✦", NpcVisual.COL_GOLD)
				_:
					_finish_now()

		_:
			_finish_now()

func _step_beat_anim(_delta: float) -> void:
	var c := ARENA.get_center()
	if story_id == "lv0_fruit_fusion" and _beat == 2:
		var t := clampf(_beat_t / 1.25, 0.0, 1.0)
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
		if _beat <= 1:
			for k in range(6):
				var p := fmod(_beat_t * 0.7 + float(k) * 0.167, 1.0)
				var ang := float(k) * TAU / 6.0 + _beat_t * 0.4
				var pos := (c + Vector2(-210.0, -30.0)) + Vector2(cos(ang), sin(ang)) * (130.0 * (1.0 - p))
				draw_string(f, pos, "dx", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.37, 0.95, 0.90, p * 0.85))
		elif _beat == 2 or _beat == 3:
			for k in range(6):
				var p := fmod(_beat_t * 0.8 + float(k) * 0.167, 1.0)
				var ang := float(k) * TAU / 6.0 - _beat_t * 0.5
				var pos := (c + Vector2(210.0, -30.0)) + Vector2(cos(ang), sin(ang)) * (24.0 + 115.0 * p)
				draw_string(f, pos, "∂", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.83, 0.52, 0.65, (1.0 - p) * 0.9))
		elif _beat >= 4 and _beat <= 7:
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

	# 第 1 章主线离章：方形门缓缓合拢，有序点阵向前方热力学无序粒子场散开
	elif story_id == "lv1_chapter_clear_main":
		# 柔和深蓝灰分层背景（告别全黑底）
		for band in range(8):
			var u0 := float(band) / 8.0
			var u1 := float(band + 1) / 8.0
			var col_b := Color(0.06, 0.08, 0.15, 0.88).lerp(Color(0.14, 0.11, 0.18, 0.88), u0)
			draw_rect(Rect2(ARENA.position.x, lerpf(ARENA.position.y, ARENA.end.y, u0),
				ARENA.size.x, ARENA.size.y * (u1 - u0) + 1.0), col_b, true)
		var close_p := clampf((_beat_t * 0.45) if _beat == 0 else 1.0, 0.0, 1.0)
		var door_c := Vector2(ARENA.position.x + 215.0, c.y - 12.0)
		var door_w := 148.0
		var door_h := 168.0
		var door_rect := Rect2(door_c - Vector2(door_w * 0.5, door_h * 0.5), Vector2(door_w, door_h))
		# 门后暖光随合拢渐暗
		draw_rect(door_rect, Color(1.0, 0.82, 0.42, 0.18 * (1.0 - close_p * 0.65)), true)
		# 左右门扇向中线合拢
		var leaf_w := door_w * 0.5 * (0.22 + 0.78 * close_p)
		draw_rect(Rect2(door_rect.position, Vector2(leaf_w, door_h)), Color(0.11, 0.14, 0.22, 0.92), true)
		draw_rect(Rect2(Vector2(door_rect.end.x - leaf_w, door_rect.position.y), Vector2(leaf_w, door_h)), Color(0.11, 0.14, 0.22, 0.92), true)
		draw_rect(door_rect, NpcVisual.COL_GOLD, false, 2.2)
		# 门缝光柱
		var gap := maxf(door_w - leaf_w * 2.0, 2.0)
		draw_rect(Rect2(door_c.x - gap * 0.5, door_rect.position.y + 4.0, gap, door_h - 8.0),
			Color(1.0, 0.88, 0.56, 0.35 + 0.35 * (1.0 - close_p)), true)
		# 从左到右：有序惯性点阵 -> 熵增布朗散射粒子（“一个越走越乱的地方”）
		var order_glyphs := ["F", "a", "→", "=", "m", "·"]
		var chaos_glyphs := ["S", "k", "T", "Δ", "~", "·"]
		for gx in range(14):
			for gy in range(6):
				var frac := float(gx) / 13.0
				var bx := lerpf(ARENA.position.x + 330.0, ARENA.end.x - 36.0, frac)
				var by := lerpf(ARENA.position.y + 52.0, ARENA.end.y - 52.0, float(gy) / 5.0)
				var seed_a := float(gx * 19 + gy * 37)
				var disorder := pow(frac, 1.75)
				var jitter := Vector2(
					sin(_beat_t * (1.6 + disorder * 3.8) + seed_a) * 42.0 * disorder,
					cos(_beat_t * (1.9 + disorder * 3.3) + seed_a * 1.3) * 34.0 * disorder
				)
				var pt := Vector2(bx, by) + jitter
				var gch: String = order_glyphs[(gx + gy) % order_glyphs.size()] if frac < 0.45 else chaos_glyphs[(gx * 3 + gy) % chaos_glyphs.size()]
				var gcol := Color(0.58, 0.72, 0.92, 0.48).lerp(Color(1.0, 0.64, 0.38, 0.78), disorder)
				draw_string(f, pt, gch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, gcol)

	# 第 1 章隐藏线离章：圆心诺特对称环柔和敛光，外圈对称破缺并向无序热浴弥散
	elif story_id == "lv1_chapter_clear_hidden":
		for band in range(8):
			var u0 := float(band) / 8.0
			var u1 := float(band + 1) / 8.0
			var col_b := Color(0.07, 0.06, 0.16, 0.88).lerp(Color(0.06, 0.12, 0.18, 0.88), u0)
			draw_rect(Rect2(ARENA.position.x, lerpf(ARENA.position.y, ARENA.end.y, u0),
				ARENA.size.x, ARENA.size.y * (u1 - u0) + 1.0), col_b, true)
		var dim_p := clampf((_beat_t * 0.4) if _beat == 0 else 0.85, 0.0, 0.85)
		var ring_c := c + Vector2(0.0, -28.0)
		var pulse_h := 0.5 + 0.5 * sin(_beat_t * 2.4)
		# 内圈守恒对称环
		for ri in range(3):
			var rad := 44.0 + float(ri) * 38.0
			var alpha := (0.68 - float(ri) * 0.15) * (1.0 - dim_p * 0.45) + 0.12 * pulse_h
			draw_arc(ring_c, rad, 0.0, TAU, 48, Color(0.37, 0.95, 0.90, alpha), 1.8)
		# 守恒量符号沿内圈匀速公转（一路上守恒的东西，一样也没少）
		var cons := ["p", "L", "E", "○"]
		for ci in range(cons.size()):
			var ang := _beat_t * 0.65 + float(ci) * PI * 0.5
			var cp := ring_c + Vector2(cos(ang), sin(ang)) * 64.0
			draw_string(f, cp - Vector2(5.0, -5.0), cons[ci], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.94, 1.0, 0.88))
		# 外圈波纹向外扩散并逐渐失序成随机热运动符号
		var ent_glyphs := ["S", "Δ", "k", "T", "~", "·"]
		for k in range(36):
			var base_ang := float(k) * TAU / 36.0
			var wave := fmod(_beat_t * 0.24 + float(k % 6) / 6.0, 1.0)
			var rad_out := lerpf(130.0, 390.0, wave)
			var chaos := pow(wave, 1.6)
			var jit := Vector2(
				sin(_beat_t * 3.1 + float(k) * 2.3) * 32.0 * chaos,
				cos(_beat_t * 2.7 + float(k) * 1.7) * 24.0 * chaos
			)
			var ep := ring_c + Vector2(cos(base_ang) * rad_out, sin(base_ang) * rad_out * 0.52) + jit
			if ARENA.grow(-18.0).has_point(ep):
				var ecol := Color(0.37, 0.95, 0.90, (1.0 - wave) * 0.72).lerp(Color(1.0, 0.68, 0.42, (1.0 - wave * 0.7) * 0.78), chaos)
				draw_string(f, ep, ent_glyphs[k % ent_glyphs.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ecol)

	# 绘制可吃掉的推进节点（与战斗内 # 拾取圆环同源视觉语言）
	if _pickup_active:
		# 果实节点直接由 NpcVisual("fruit") 呈现本体，只叠加外围脉冲拾取提示环
		var pulse := 0.5 + 0.5 * sin(_beat_t * 5.0)
		var ripple := fmod(_beat_t * 1.1, 1.0)
		var col := _pickup_color
		draw_arc(_pickup_pos, 22.0 + ripple * 22.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, (1.0 - ripple) * 0.55), 1.6)
		if not (story_id == "lv0_fruit_fusion" and _beat == 1):
			draw_circle(_pickup_pos, 18.0 + pulse * 2.0, Color(col.r, col.g, col.b, 0.16))
			draw_circle(_pickup_pos, 15.0, Color(0.05, 0.06, 0.12, 0.92))
			draw_arc(_pickup_pos, 15.0, 0.0, TAU, 28, col, 2.0)
			var gw := f.get_string_size(_pickup_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(f, Vector2(_pickup_pos.x - gw * 0.5, _pickup_pos.y + 6.5),
				_pickup_glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
		# 全游戏第一次剧情演出（lv0_sigma 第 0 拍）：直观引导玩家移动奇点触碰节点继续
		if story_id == "lv0_sigma" and _beat == 0:
			if _avatar != null:
				var from_p := _avatar.global_position
				var to_p := _pickup_pos
				var seg := to_p - from_p
				var dist := seg.length()
				if dist > 36.0:
					var dir := seg / dist
					var d := 20.0
					while d < dist - 22.0:
						var p0 := from_p + dir * d
						var p1 := from_p + dir * minf(d + 8.0, dist - 22.0)
						draw_line(p0, p1, Color(0.37, 0.95, 0.90, 0.55), 1.6)
						d += 15.0
			var tip := "WASD / 方向键 移动触碰 ▸ 继续"
			var tw2 := f.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			var bw := tw2 + 18.0
			var bh := 24.0
			var bx := clampf(_pickup_pos.x - bw * 0.5, ARENA.position.x + 8.0, ARENA.end.x - bw - 8.0)
			var by := _pickup_pos.y - 48.0 - 3.0 * pulse
			draw_rect(Rect2(bx, by, bw, bh), Color(0.05, 0.08, 0.14, 0.90), true)
			draw_rect(Rect2(bx, by, bw, bh), Color(0.37, 0.95, 0.90, 0.90), false, 1.5)
			draw_string(f, Vector2(bx + 9.0, by + 17.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.98, 1.0, 1.0))
