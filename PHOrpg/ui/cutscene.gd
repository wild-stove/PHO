class_name Cutscene
extends CanvasLayer
## 片头 / 死亡演出：按顺序播放若干张图，每张停留固定秒数。
##
## 现在是占位图（art/placeholder/*.png）。**换内容 = 换图片或改 CutsceneLibrary 里的数组**，
## 这里一行都不用动。以后要换成真正的动画（序列帧 / 视频），也只需要替换 _show_current 与
## 推进逻辑 —— 上层只等 finished 信号。

signal finished()

const LAYER_INDEX := 90

@export var seconds_per_frame: float = 5.0
@export var skippable: bool = true

var _frames: Array = []
var _index: int = 0
var _timer: float = 0.0
var _playing: bool = false
var _skip_held: bool = false

var _back: ColorRect
var _view: TextureRect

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

	visible = false
	set_process(false)

func play(paths: Array, seconds: float = -1.0) -> void:
	_frames = paths.duplicate()
	if seconds > 0.0:
		seconds_per_frame = seconds
	_index = 0
	_timer = 0.0
	_playing = true
	visible = true
	# 上一界面残留的按住状态不能被当成「跳过」
	_skip_held = Input.is_action_pressed("confirm") or Input.is_action_pressed("cancel")
	set_process(true)
	_show_current()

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
	_show_current()

func _finish() -> void:
	_playing = false
	visible = false
	set_process(false)
	finished.emit()

func _process(delta: float) -> void:
	if not _playing:
		return
	if skippable:
		var held := Input.is_action_pressed("confirm") or Input.is_action_pressed("cancel")
		if held and not _skip_held:
			_skip_held = true
			next_frame()
			return
		_skip_held = held
	_timer += delta
	if _timer >= seconds_per_frame:
		next_frame()
