class_name Cutscene
extends CanvasLayer
## 片头 / 死亡演出控制器：
##   - 保留 play(paths, seconds) 兼容旧测试与静态图序列；
##   - play_lv0_intro(player_name): 第 0 章 8 幕定制片头（含《高中物理奥林匹克竞赛标准教材》特写）；
##   - play_death_screen(player_name, death_count, enemy_id): 2.5 秒奇点碎裂 + Σ 单行台词 + 选项。

signal finished()
signal death_continue_requested()
signal death_menu_requested()

const LAYER_INDEX := 90

enum Mode { LEGACY, INTRO_LV0, DEATH_LV0 }

@export var seconds_per_frame: float = 5.0
@export var skippable: bool = true

const INTRO_BEATS := [
	{"dur": 2.8, "sub": ""},
	{"dur": 3.5, "sub": "凌晨两点。"},
	{"dur": 3.5, "sub": "还剩最后一道。"},
	{"dur": 3.4, "sub": "你认得每一个符号。"},
	{"dur": 4.2, "sub": "可你从没问过它们，是从哪里来的。"},
	{"dur": 3.2, "sub": ""},
	{"dur": 3.8, "sub": "它们想告诉你。"},
	{"dur": 3.0, "sub": "醒醒。"},
]

const DEATH_POOL_MID := [
	"部分和，还不够大。",
	"误差会收敛的。",
	"你离终点，又近了一个 δ。",
	"这一项，不算发散。",
	"累积，本来就很慢。",
]

var _mode: int = Mode.LEGACY
var _frames: Array = []
var _index: int = 0
var _timer: float = 0.0
var _playing: bool = false
var _skip_held: bool = false

var _player_name: String = "x"
var _death_count: int = 1
var _death_line: String = ""
var _death_choice: int = 0 # 0 = 从存档点继续, 1 = 回到主界面
var _death_shards: Array = []
var _death_ready: bool = false
var _left_held: bool = false
var _right_held: bool = false

var _back: ColorRect
var _view: TextureRect
var _stage: Node2D
var _intro_tex_desk: Texture2D = null
var _intro_tex_symbols: Texture2D = null
var _intro_tex_tree: Texture2D = null

func _ensure_intro_textures() -> void:
	if _intro_tex_desk == null and ResourceLoader.exists("res://art/intro/intro_desk.png"):
		_intro_tex_desk = load("res://art/intro/intro_desk.png") as Texture2D
	if _intro_tex_symbols == null and ResourceLoader.exists("res://art/intro/intro_symbols.png"):
		_intro_tex_symbols = load("res://art/intro/intro_symbols.png") as Texture2D
	if _intro_tex_tree == null and ResourceLoader.exists("res://art/intro/intro_tree.png"):
		_intro_tex_tree = load("res://art/intro/intro_tree.png") as Texture2D

func _ready() -> void:
	layer = LAYER_INDEX
	_back = ColorRect.new()
	_back.name = "Back"
	_back.color = Color.BLACK
	_back.anchor_right = 1.0
	_back.anchor_bottom = 1.0
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)

	_view = TextureRect.new()
	_view.name = "View"
	_view.anchor_right = 1.0
	_view.anchor_bottom = 1.0
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)

	_stage = Node2D.new()
	_stage.name = "Stage"
	_stage.draw.connect(_on_stage_draw)
	add_child(_stage)

	visible = false
	set_process(false)

func play(paths: Array, seconds: float = -1.0) -> void:
	_mode = Mode.LEGACY
	_frames = paths.duplicate()
	if seconds > 0.0:
		seconds_per_frame = seconds
	_index = 0
	_timer = 0.0
	_playing = true
	visible = true
	_view.visible = true
	_stage.visible = false
	_skip_held = Input.is_action_pressed("confirm") or Input.is_action_pressed("cancel")
	set_process(true)
	_show_current()

func play_lv0_intro(p_name: String = "x") -> void:
	_mode = Mode.INTRO_LV0
	_player_name = p_name if p_name.strip_edges() != "" else "x"
	_frames = INTRO_BEATS.duplicate()
	_index = 0
	_timer = 0.0
	_playing = true
	visible = true
	_view.visible = false
	_stage.visible = true
	_skip_held = Input.is_action_pressed("confirm") or Input.is_action_pressed("cancel")
	set_process(true)
	_stage.queue_redraw()

static func pick_death_line(p_name: String, deaths: int, enemy_id: String) -> String:
	var nm := p_name if p_name.strip_edges() != "" else "x"
	if enemy_id == "lim":
		return "差一点。……你也差一点。"
	if enemy_id == "fusion":
		return "累积，和变化。你只差一点了。"
	if enemy_id in ["series", "diff", "remainder", "product"]:
		return "很小的项，也会加起来。"
	if deaths <= 1:
		return "还没到终点。"
	if deaths == 2:
		return "%s，再来一次。" % nm
	if deaths == 3:
		return "每一次，都会被加进去。"
	if deaths >= 10:
		return "你已经累积了很多次。我都记着。"
	return String(DEATH_POOL_MID[(deaths - 4) % DEATH_POOL_MID.size()])

func play_death_screen(p_name: String, deaths: int, enemy_id: String = "") -> void:
	_mode = Mode.DEATH_LV0
	_player_name = p_name if p_name.strip_edges() != "" else "x"
	_death_count = maxi(deaths, 1)
	_death_line = pick_death_line(_player_name, _death_count, enemy_id)
	_death_choice = 0
	_death_ready = false
	_index = 0
	_timer = 0.0
	_playing = true
	visible = true
	_view.visible = false
	_stage.visible = true
	_skip_held = Input.is_action_pressed("confirm") or Input.is_action_pressed("cancel")
	_left_held = Input.is_action_pressed("move_left")
	_right_held = Input.is_action_pressed("move_right")
	_spawn_death_shards()
	set_process(true)
	_stage.queue_redraw()

func _spawn_death_shards() -> void:
	_death_shards.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var center := Vector2(640.0, 290.0)
	for i in range(36):
		var ang := rng.randf_range(0.0, TAU)
		var spd := rng.randf_range(45.0, 240.0)
		_death_shards.append({
			"pos": center + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)),
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"r": rng.randf_range(2.2, 5.5),
			"col": Color("#ff337a") if i % 3 == 0 else Color("#fff2f8"),
		})

func stop() -> void:
	_playing = false
	visible = false
	set_process(false)

func is_playing() -> bool:
	return _playing

func frame_index() -> int:
	return _index

func frame_count() -> int:
	return _frames.size()

func _show_current() -> void:
	if _index < 0 or _index >= _frames.size():
		_view.texture = null
		return
	var path := String(_frames[_index])
	_view.texture = load(path) if ResourceLoader.exists(path) else null

func next_frame() -> void:
	_index += 1
	_timer = 0.0
	if _index >= _frames.size():
		_finish()
		return
	if _mode == Mode.LEGACY:
		_show_current()
	else:
		_stage.queue_redraw()

func _finish() -> void:
	_playing = false
	visible = false
	set_process(false)
	finished.emit()

func _process(delta: float) -> void:
	if not _playing:
		return
	_timer += delta

	if _mode == Mode.DEATH_LV0:
		for s in _death_shards:
			s["pos"] = (s["pos"] as Vector2) + (s["vel"] as Vector2) * delta
			s["vel"] = (s["vel"] as Vector2) * (1.0 - clampf(delta * 2.2, 0.0, 0.9))
			s["vel"] = (s["vel"] as Vector2) + Vector2(0.0, 42.0 * delta)
		if _timer >= 1.15:
			_death_ready = true
		if _death_ready:
			var l := Input.is_action_pressed("move_left")
			var r := Input.is_action_pressed("move_right")
			if (l and not _left_held) or (r and not _right_held):
				_death_choice = 1 - _death_choice
			_left_held = l
			_right_held = r
			var conf := Input.is_action_pressed("confirm") or Input.is_action_pressed("interact")
			if conf and not _skip_held:
				_skip_held = true
				var ch := _death_choice
				stop()
				if ch == 0:
					death_continue_requested.emit()
				else:
					death_menu_requested.emit()
				return
			_skip_held = conf
		_stage.queue_redraw()
		return

	if _mode == Mode.INTRO_LV0:
		if Input.is_action_just_pressed("cancel"):
			_finish()
			return
		var held := Input.is_action_pressed("confirm") or Input.is_action_pressed("interact")
		if skippable and held and not _skip_held:
			_skip_held = true
			next_frame()
			return
		_skip_held = held
		var dur: float = float(INTRO_BEATS[_index]["dur"]) if _index < INTRO_BEATS.size() else 3.0
		_stage.queue_redraw()
		if _timer >= dur:
			next_frame()
		return

	# LEGACY 模式
	if skippable:
		var held := Input.is_action_pressed("confirm") or Input.is_action_pressed("cancel")
		if held and not _skip_held:
			_skip_held = true
			next_frame()
			return
		_skip_held = held
	if _timer >= seconds_per_frame:
		next_frame()

# ---------------------------------------------------------------- 画面绘制

func _on_stage_draw() -> void:
	var f := NpcVisual._font()
	if _mode == Mode.DEATH_LV0:
		_draw_death(f)
	elif _mode == Mode.INTRO_LV0:
		_draw_intro(f)

func _draw_death(f: Font) -> void:
	var c := Vector2(640.0, 290.0)
	# 0~0.35s 奇点闪烁破裂 -> 碎片四散
	if _timer < 0.30:
		var shake := Vector2(sin(_timer * 90.0) * 4.0, cos(_timer * 75.0) * 3.0)
		_stage.draw_circle(c + shake, 16.0, Color("#fff2f8"))
		_stage.draw_circle(c + shake, 7.0, Color("#ff337a"))
	else:
		var shard_a := clampf(1.0 - (_timer - 0.30) / 1.8, 0.0, 1.0)
		for s in _death_shards:
			var col: Color = s["col"]
			_stage.draw_circle(s["pos"], float(s["r"]), Color(col.r, col.g, col.b, shard_a))

	# 单行 Σ 台词淡入
	var line_a := clampf((_timer - 0.55) / 0.65, 0.0, 1.0)
	if line_a > 0.01:
		var tw := f.get_string_size(_death_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_stage.draw_string(f, Vector2(640.0 - tw * 0.5, 368.0), _death_line,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.94, 0.96, 1.0, line_a))

	# 两个选项
	if _death_ready:
		var opt_a := clampf((_timer - 1.15) / 0.45, 0.0, 1.0)
		var o0 := "[ 从存档点继续 ]"
		var o1 := "[ 回到主界面 ]"
		var c0 := Color(1.0, 0.80, 0.34, opt_a) if _death_choice == 0 else Color(0.55, 0.62, 0.76, opt_a)
		var c1 := Color(1.0, 0.80, 0.34, opt_a) if _death_choice == 1 else Color(0.55, 0.62, 0.76, opt_a)
		var w0 := f.get_string_size(o0, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var w1 := f.get_string_size(o1, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_stage.draw_string(f, Vector2(470.0 - w0 * 0.5, 468.0), o0, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c0)
		_stage.draw_string(f, Vector2(810.0 - w1 * 0.5, 468.0), o1, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c1)

	# 右下角极淡的 Σ = 死亡次数
	var meta_txt := "Σ = %d" % _death_count
	var mw := f.get_string_size(meta_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_stage.draw_string(f, Vector2(1248.0 - mw, 694.0), meta_txt,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.64, 0.78, 0.24))

func _draw_intro_tex(tex: Texture2D, a: float, zoom_from: float, zoom_to: float, dur: float) -> void:
	if tex == null:
		return
	var u := clampf(_timer / maxf(dur, 0.1), 0.0, 1.0)
	var z := lerpf(zoom_from, zoom_to, u)
	var sz := Vector2(1280.0, 720.0) * z
	var pos := (Vector2(1280.0, 720.0) - sz) * 0.5
	_stage.draw_texture_rect(tex, Rect2(pos, sz), false, Color(1.0, 1.0, 1.0, a))
	# 底部柔和压暗条确保字幕永远清晰可读
	_stage.draw_rect(Rect2(0.0, 560.0, 1280.0, 160.0), Color(0.01, 0.02, 0.04, 0.68 * a), true)

func _draw_intro(f: Font) -> void:
	if _index < 0 or _index >= INTRO_BEATS.size():
		return
	_ensure_intro_textures()
	var dur: float = float(INTRO_BEATS[_index]["dur"])
	var fade_in := clampf(_timer / 0.55, 0.0, 1.0)
	var fade_out := clampf((dur - _timer) / 0.45, 0.0, 1.0)
	var alpha := minf(fade_in, fade_out)

	match _index:
		0:
			# 幕 1：黑屏命令行 C:\Users\{name}> _
			var blink := "_" if int(_timer * 2.4) % 2 == 0 else " "
			var cmd := "C:\\Users\\%s> %s" % [_player_name, blink]
			_stage.draw_string(f, Vector2(140.0, 340.0), cmd,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.86, 0.90, 0.94, alpha))
		1:
			# 幕 2：台灯下的书桌 + 《高中物理奥林匹克竞赛标准教材》插画
			if _intro_tex_desk != null:
				_draw_intro_tex(_intro_tex_desk, alpha, 1.00, 1.05, dur)
			else:
				_draw_intro_desk_and_textbook(f, alpha)
		2:
			# 幕 3：草稿纸特写
			if _intro_tex_symbols != null:
				_draw_intro_tex(_intro_tex_symbols, alpha, 1.08, 1.12, dur)
			else:
				_draw_intro_draft_paper(f, alpha, false, false)
		3:
			# 幕 4：笔尖与草稿纸
			if _intro_tex_symbols != null:
				_draw_intro_tex(_intro_tex_symbols, alpha, 1.12, 1.05, dur)
			else:
				_draw_intro_draft_paper(f, alpha, true, false)
		4:
			# 幕 5：纸上的符号浮起来（∫、∂、+C）
			if _intro_tex_symbols != null:
				_draw_intro_tex(_intro_tex_symbols, alpha, 1.05, 1.00, dur)
			else:
				_draw_intro_draft_paper(f, alpha, false, true)
		5:
			# 幕 6：等号后亮起白炽奇点 + 巨树剪影渐显
			if _intro_tex_tree != null:
				_draw_intro_tex(_intro_tex_tree, alpha * 0.55, 1.12, 1.08, dur)
			_draw_intro_roots_grow(f, alpha)
		6:
			# 幕 7：镜头后拉，草稿纸长成无顶巨树
			if _intro_tex_tree != null:
				_draw_intro_tex(_intro_tex_tree, alpha, 1.08, 1.00, dur)
			else:
				_draw_intro_world_tree(alpha)
		7:
			# 幕 8：画面收缩成白色奇点（中心品红）
			var r := lerpf(28.0, 10.0, clampf(_timer / 1.8, 0.0, 1.0))
			var pulse := 0.5 + 0.5 * sin(_timer * 5.0)
			_stage.draw_circle(Vector2(640.0, 320.0), r * 2.6 + pulse * 6.0, Color(1.0, 0.2, 0.48, 0.22 * alpha))
			_stage.draw_circle(Vector2(640.0, 320.0), r, Color(1.0, 0.95, 0.98, alpha))
			_stage.draw_circle(Vector2(640.0, 320.0), r * 0.42, Color(1.0, 0.2, 0.48, alpha))

	# 底部字幕
	var sub: String = String(INTRO_BEATS[_index]["sub"])
	if sub != "":
		var tw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_stage.draw_string(f, Vector2(640.0 - tw * 0.5, 616.0), sub,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.97, 1.0, alpha))

	# 右下角轻提示（清晰可读又不喧宾夺主）
	_stage.draw_string(f, Vector2(1056.0, 694.0), "[Enter] 下一幕  [Esc] 跳过",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.78, 0.85, 0.96, 0.85))

func _draw_intro_desk_and_textbook(f: Font, a: float) -> void:
	# 暖色台灯光锥
	_stage.draw_colored_polygon(PackedVector2Array([
		Vector2(360, 70), Vector2(460, 70), Vector2(960, 520), Vector2(180, 520)
	]), Color(1.0, 0.86, 0.55, 0.08 * a))
	# 深木色桌面
	_stage.draw_rect(Rect2(140, 440, 1000, 110), Color(0.10, 0.08, 0.07, a), true)
	_stage.draw_line(Vector2(140, 440), Vector2(1140, 440), Color(0.32, 0.26, 0.20, 0.7 * a), 2.0)

	# 左侧：《高中物理奥林匹克竞赛标准教材》（标志性白底封面 + 蓝橙渐变弧线 + 三枚蓝色六边形徽标）
	var bx := 380.0
	var by := 195.0
	var bw := 210.0
	var bh := 268.0
	# 书脊与书页厚度
	_stage.draw_rect(Rect2(bx - 22, by + 6, 22, bh - 4), Color(0.90, 0.91, 0.93, a), true)
	_stage.draw_rect(Rect2(bx - 22, by + 6, 22, 34), Color(0.94, 0.58, 0.12, a), true)
	# 白底主封面
	_stage.draw_rect(Rect2(bx, by, bw, bh), Color(0.96, 0.97, 0.99, a), true)
	_stage.draw_rect(Rect2(bx, by, bw, bh), Color(0.68, 0.74, 0.84, a), false, 1.5)
	# 底部标志性蓝橙对称弧线（左右向上扬起，中间留白竖缝）
	_stage.draw_colored_polygon(PackedVector2Array([
		Vector2(bx, by + bh), Vector2(bx, by + bh - 68),
		Vector2(bx + bw * 0.47, by + bh - 22), Vector2(bx + bw * 0.47, by + bh)
	]), Color(0.08, 0.52, 0.82, 0.92 * a))
	_stage.draw_colored_polygon(PackedVector2Array([
		Vector2(bx + bw * 0.53, by + bh), Vector2(bx + bw * 0.53, by + bh - 22),
		Vector2(bx + bw, by + bh - 68), Vector2(bx + bw, by + bh)
	]), Color(0.08, 0.52, 0.82, 0.92 * a))
	_stage.draw_colored_polygon(PackedVector2Array([
		Vector2(bx, by + bh), Vector2(bx, by + bh - 26),
		Vector2(bx + bw * 0.47, by + bh - 6), Vector2(bx + bw * 0.47, by + bh)
	]), Color(0.95, 0.52, 0.12, 0.95 * a))
	_stage.draw_colored_polygon(PackedVector2Array([
		Vector2(bx + bw * 0.53, by + bh), Vector2(bx + bw * 0.53, by + bh - 6),
		Vector2(bx + bw, by + bh - 26), Vector2(bx + bw, by + bh)
	]), Color(0.95, 0.52, 0.12, 0.95 * a))
	# 中央轨道圆环 + 三枚蓝色六边形（简化为三个紧密深蓝六边形团）
	var hc := Vector2(bx + bw * 0.5, by + 150.0)
	_stage.draw_arc(hc, 28.0, 0.0, TAU, 28, Color(0.55, 0.62, 0.72, 0.35 * a), 1.0)
	_stage.draw_arc(hc, 44.0, 0.0, TAU, 32, Color(0.55, 0.62, 0.72, 0.24 * a), 1.0)
	for off in [Vector2(0, -7), Vector2(-7, 5), Vector2(7, 5)]:
		_stage.draw_circle(hc + off, 6.5, Color(0.14, 0.36, 0.78, a))
	# 顶部蓝六边形小标 + 书名
	_stage.draw_circle(Vector2(bx + bw * 0.5, by + 24.0), 6.0, Color(0.16, 0.24, 0.68, a))
	_stage.draw_string(f, Vector2(bx + 18.0, by + 56.0), "高中物理奥林匹克竞赛", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.12, 0.38, 0.64, a))
	_stage.draw_string(f, Vector2(bx + 46.0, by + 84.0), "标准教材", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.92, 0.36, 0.08, a))
	_stage.draw_string(f, Vector2(bx + 82.0, by + 104.0), "第2版", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.88, 0.56, 0.14, a))

	# 右侧摊开的草稿纸与凉掉的水杯
	_stage.draw_rect(Rect2(635, 310, 210, 140), Color(0.92, 0.90, 0.84, 0.92 * a), true)
	for row in range(5):
		_stage.draw_line(Vector2(652, 336 + row * 22), Vector2(825, 336 + row * 22), Color(0.45, 0.52, 0.64, 0.28 * a), 1.0)
	_stage.draw_string(f, Vector2(656, 360), "数学基础 · 微积分", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.22, 0.26, 0.34, 0.85 * a))
	_stage.draw_string(f, Vector2(656, 404), "∫ f(x) dx = ...", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.14, 0.18, 0.28, 0.9 * a))
	# 水杯
	_stage.draw_rect(Rect2(890, 362, 54, 78), Color(0.60, 0.72, 0.84, 0.35 * a), true)
	_stage.draw_rect(Rect2(890, 362, 54, 78), Color(0.76, 0.86, 0.94, 0.65 * a), false, 1.5)
	_stage.draw_rect(Rect2(894, 396, 46, 40), Color(0.32, 0.66, 0.86, 0.45 * a), true)

func _draw_intro_draft_paper(f: Font, a: float, show_pen: bool, lift_symbols: bool) -> void:
	var px := 280.0
	var py := 130.0
	var pw := 720.0
	var ph := 390.0
	_stage.draw_rect(Rect2(px, py, pw, ph), Color(0.93, 0.91, 0.85, 0.96 * a), true)
	for r in range(1, 11):
		_stage.draw_line(Vector2(px + 24, py + r * 35), Vector2(px + pw - 24, py + r * 35), Color(0.45, 0.56, 0.72, 0.22 * a), 1.0)
	var ink := Color(0.14, 0.18, 0.28, 0.72 * a)
	_stage.draw_string(f, Vector2(px + 48, py + 70), "lim (x→a) f(x) = L   |   dy = f'(x) dx", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
	_stage.draw_string(f, Vector2(px + 48, py + 140), "∂f/∂x · ∂x/∂y · ∂y/∂f = -1", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
	_stage.draw_string(f, Vector2(px + 48, py + 210), "e^(iθ) = cosθ + i sinθ", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)

	var lift := clampf(_timer / 2.6, 0.0, 1.0) if lift_symbols else 0.0
	# 最后一行停在 ∫ₐᵇ f(x) dx =
	var main_col := Color(0.08, 0.12, 0.22, a)
	_stage.draw_string(f, Vector2(px + 86, py + 312 - lift * 46.0), "∫", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, Color(0.10, 0.54, 0.62, a) if lift_symbols else main_col)
	_stage.draw_string(f, Vector2(px + 124, py + 306), "f(x) dx  =", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, main_col)
	if lift_symbols:
		_stage.draw_string(f, Vector2(px + 430 + sin(_timer * 2.0) * 12.0, py + 240 - lift * 52.0), "∂", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(0.76, 0.26, 0.44, a))
		# 行尾掉落的 +C
		_stage.draw_string(f, Vector2(px + 610, py + 306 + lift * lift * 120.0), "+C", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.18, 0.55, 0.68, a * (1.0 - lift * 0.4)))
	if show_pen:
		# 悬停的黑色中性笔笔尖
		var tip := Vector2(px + 332.0, py + 296.0 + sin(_timer * 2.5) * 2.0)
		_stage.draw_line(tip, tip + Vector2(120.0, -96.0), Color(0.12, 0.14, 0.20, a), 8.0)
		_stage.draw_line(tip, tip + Vector2(16.0, -13.0), Color(0.78, 0.82, 0.88, a), 3.0)

func _draw_intro_roots_grow(f: Font, a: float) -> void:
	var t := clampf(_timer / 2.6, 0.0, 1.0)
	var eq_pos := Vector2(640.0, 290.0)
	_stage.draw_string(f, Vector2(440.0, 302.0), "∫ f(x) dx  =", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.68, 0.78, 0.92, 0.55 * a))
	# 等号后亮起白炽奇点
	_stage.draw_circle(eq_pos, 26.0 * t + 6.0, Color(1.0, 0.2, 0.48, 0.26 * a))
	_stage.draw_circle(eq_pos, 10.0, Color(1.0, 0.95, 0.98, a))
	_stage.draw_circle(eq_pos, 4.5, Color(1.0, 0.2, 0.48, a))
	# 向下扎根的枝条线条
	for i in range(-4, 5):
		var spread := float(i) * 58.0
		var end_p := eq_pos + Vector2(spread * t, (210.0 + absf(float(i)) * 18.0) * t)
		var mid_p := eq_pos.lerp(end_p, 0.5) + Vector2(sin(float(i) * 1.7) * 28.0, 12.0)
		_stage.draw_polyline(PackedVector2Array([eq_pos, mid_p, end_p]), Color(0.32, 0.52, 0.72, 0.65 * a), 2.2, true)

func _draw_intro_world_tree(a: float) -> void:
	var t := clampf(_timer / 3.0, 0.0, 1.0)
	var g_y := 520.0
	# 大地
	_stage.draw_rect(Rect2(0, g_y, 1280, 200), Color(0.05, 0.07, 0.13, a), true)
	# 耸入夜空的巨树剪影
	var top_y := lerpf(360.0, 20.0, t)
	var trunk := PackedVector2Array([
		Vector2(540, g_y + 10), Vector2(598, 340), Vector2(612, top_y),
		Vector2(668, top_y), Vector2(682, 340), Vector2(740, g_y + 10),
	])
	_stage.draw_colored_polygon(trunk, Color(0.09, 0.16, 0.26, 0.92 * a))
	for c_spec in [
		[Vector2(640, top_y + 50), 260.0, 120.0],
		[Vector2(470, top_y + 140), 190.0, 90.0],
		[Vector2(810, top_y + 150), 200.0, 95.0],
	]:
		var pts := PackedVector2Array()
		var center: Vector2 = c_spec[0]
		var rx: float = float(c_spec[1]) * (0.5 + 0.5 * t)
		var ry: float = float(c_spec[2]) * (0.5 + 0.5 * t)
		for k in range(20):
			var ang := TAU * float(k) / 20.0
			pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
		_stage.draw_colored_polygon(pts, Color(0.11, 0.22, 0.34, 0.55 * a))
