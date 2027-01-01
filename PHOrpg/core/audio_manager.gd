extends Node
## 全局音频管理器（Autoload：AudioManager）
## - BGM 双通道平滑 Crossfade，自动扫描 res://audio/bgm/<track_id>.(ogg|mp3|wav)
## - 同曲切图不重播；进战斗 / 进商店自动切换，退出自动回切
## - SFX 多声道对象池，支持 res://audio/sfx/<sfx_id>.(wav|ogg) 与按说话人分音高的打字机提示音
## - 自动对接 default_bus_layout.tres 的 BGM / SFX 总线与 SettingsWindow 音量配置

const BGM_DIR := "res://audio/bgm/"
const SFX_DIR := "res://audio/sfx/"
const BGM_EXTS := [".ogg", ".mp3", ".wav"]
const SFX_EXTS := [".wav", ".ogg", ".mp3"]
const SFX_POOL_SIZE := 8
const SILENT_DB := -28.0

var current_bgm_id: String = ""
var _saved_explore_bgm: String = ""

var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _active_is_a: bool = true
var _fade_tween: Tween = null

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _stream_cache: Dictionary = {}
var _last_voice_ms: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.name = "BgmA"
	_bgm_a.bus = _bus_or_master("BGM")
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.name = "BgmB"
	_bgm_b.bus = _bus_or_master("BGM")
	add_child(_bgm_b)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		p.bus = _bus_or_master("SFX")
		add_child(p)
		_sfx_pool.append(p)

func _bus_or_master(bus_name: String) -> StringName:
	return StringName(bus_name) if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"

func _find_stream(dir: String, id: String, exts: Array) -> AudioStream:
	var cache_key := dir + id
	if _stream_cache.has(cache_key):
		return _stream_cache[cache_key] as AudioStream
	for ext in exts:
		var ext_s := String(ext)
		var path := dir + id + ext_s
		var st: AudioStream = null
		if ResourceLoader.exists(path):
			st = load(path) as AudioStream
		elif ext_s == ".wav":
			var abs_p := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_p):
				st = AudioStreamWAV.load_from_file(abs_p)
		if st != null:
			_set_loop_if_supported(st, dir == BGM_DIR)
			_stream_cache[cache_key] = st
			return st
	return null

func _set_loop_if_supported(st: AudioStream, should_loop: bool) -> void:
	if not should_loop:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = true
	elif st is AudioStreamWAV:
		var w := st as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		var bytes_per_sample := 2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1
		var ch := 2 if w.stereo else 1
		if w.data.size() > 0:
			w.loop_end = int(w.data.size() / maxi(bytes_per_sample * ch, 1))

## 播放 BGM（若同名曲目已在播放则保持不断；若目录下尚无对应音频文件则静默记录 track_id，不报错）
func play_bgm(track_id: String, fade_sec: float = 0.75, volume_db: float = -3.0) -> void:
	if track_id == "":
		stop_bgm(fade_sec)
		return
	if track_id == current_bgm_id:
		return
	current_bgm_id = track_id
	var st := _find_stream(BGM_DIR, track_id, BGM_EXTS)
	if st == null:
		# 尚无对应 BGM 文件时，平滑淡出旧曲保持安静
		_fade_out_both(fade_sec)
		return

	var incoming := _bgm_b if _active_is_a else _bgm_a
	var outgoing := _bgm_a if _active_is_a else _bgm_b
	_active_is_a = not _active_is_a

	incoming.stream = st
	var instant_in := fade_sec <= 0.15
	incoming.volume_db = volume_db if instant_in else SILENT_DB
	incoming.play()

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if fade_sec <= 0.01:
		outgoing.stop()
		return
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	if not instant_in:
		_fade_tween.tween_property(incoming, "volume_db", volume_db, fade_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", SILENT_DB, maxf(fade_sec, 0.15))
		_fade_tween.chain().tween_callback(outgoing.stop)

func stop_bgm(fade_sec: float = 0.5) -> void:
	current_bgm_id = ""
	_fade_out_both(fade_sec)

func _fade_out_both(fade_sec: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if fade_sec <= 0.01:
		_bgm_a.stop()
		_bgm_b.stop()
		return
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	if _bgm_a.playing:
		_fade_tween.tween_property(_bgm_a, "volume_db", SILENT_DB, fade_sec)
	if _bgm_b.playing:
		_fade_tween.tween_property(_bgm_b, "volume_db", SILENT_DB, fade_sec)
	_fade_tween.chain().tween_callback(func() -> void:
		_bgm_a.stop()
		_bgm_b.stop()
	)

## 按地图 id 切换探索/商店/章节入口 BGM
func play_for_map(map_id: String) -> void:
	var track := "tree_explore"
	if map_id == "lv0_shop_yuan":
		track = "shop_yuan"
	elif map_id == "lv1_shop_com":
		track = "lv1_shop_com"
	elif map_id.begins_with("lv1_h_"):
		track = "lv1_hidden_explore"
	elif map_id.begins_with("lv1_"):
		track = "lv1_main_explore"
	_saved_explore_bgm = track
	play_bgm(track, 0.75)

## 战斗结束后恢复当前地图对应的探索 BGM
func restore_explore_bgm(fade_sec: float = 0.8) -> void:
	if _saved_explore_bgm != "":
		play_bgm(_saved_explore_bgm, fade_sec)
	else:
		play_bgm("tree_explore", fade_sec)

## 播放一次性音效（自动轮询对象池，缺失文件时静默忽略）
func play_sfx(sfx_id: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var st := _find_stream(SFX_DIR, sfx_id, SFX_EXTS)
	if st == null or _sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_idx % _sfx_pool.size()]
	_sfx_idx += 1
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = clampf(pitch_scale, 0.4, 2.4)
	p.play()

## 按说话人播放 UT 风格轻短音色提示
func play_voice(speaker: String) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_voice_ms < 55:
		return
	_last_voice_ms = now
	var pitch := 1.0
	match speaker:
		"Σ":
			pitch = 0.62
		"+C", "o(x)":
			pitch = 1.42
		"∫", "∫面":
			pitch = 0.88
		"∂", "∂面":
			pitch = 1.24
		"圆辅导":
			pitch = 1.18
		"∫∂融合体":
			pitch = 0.78
		"a":
			pitch = 1.32
		"诺特定理":
			pitch = 0.74
		"质心":
			pitch = 1.14
		"U", "势能 U":
			pitch = 0.84
		"γ":
			pitch = 0.96
		"ω₀", "ω0":
			pitch = 1.22
		"2/3":
			pitch = 1.36
		"δq":
			pitch = 1.46
		_:
			pitch = 1.0
	play_sfx("voice_blip", -10.0, pitch)
