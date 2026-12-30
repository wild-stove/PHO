class_name SettingsWindow
extends Win95ListWindow
## 游戏设置窗口（复用 Win95ListWindow）：
## 提供全屏/窗口切换、BGM / 音效音量（为后续音乐音效预留总线控制）与操作键位说明。

signal closed()

const CFG_PATH := "user://settings.cfg"

static var bgm_volume: float = 0.8
static var sfx_volume: float = 0.8
static var _loaded: bool = false

func _ready() -> void:
	super()
	title = "设置 / 键位说明"
	width = 480.0
	_load_config()
	relayout()

static func _load_config() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		bgm_volume = clampf(float(cfg.get_value("audio", "bgm", 0.8)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 0.8)), 0.0, 1.0)
		var fs := bool(cfg.get_value("video", "fullscreen", false))
		if fs and DisplayServer.get_name() != "headless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_apply_audio_buses()

static func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "bgm", bgm_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("video", "fullscreen", _is_fullscreen())
	cfg.save(CFG_PATH)

static func _is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

static func _apply_audio_buses() -> void:
	var bgm_idx := AudioServer.get_bus_index("BGM")
	if bgm_idx >= 0:
		AudioServer.set_bus_volume_db(bgm_idx, linear_to_db(maxf(bgm_volume, 0.0001)))
		AudioServer.set_bus_mute(bgm_idx, bgm_volume <= 0.001)
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(sfx_volume, 0.0001)))
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.001)

func header_lines() -> Array:
	return [
		"移动 / 跳跃：WASD 或 方向键",
		"交互 / 存档：E        状态 / 背包：Q",
		"确认：Enter / Space / J   取消 / 菜单：Esc / K",
		"调试终端：~（Esc 关闭）",
	]

func rows() -> Array:
	var mode_txt := "全屏" if _is_fullscreen() else "窗口"
	return [
		{"label": "显示模式：%s（按确认切换）" % mode_txt, "enabled": true},
		{"label": "BGM 音量：%d%%（按确认调节）" % int(round(bgm_volume * 100.0)), "enabled": true},
		{"label": "音效音量：%d%%（按确认调节）" % int(round(sfx_volume * 100.0)), "enabled": true},
		{"label": "返回", "enabled": true},
	]

func on_row(index: int) -> void:
	match index:
		0:
			if DisplayServer.get_name() != "headless":
				if _is_fullscreen():
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				else:
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			_save_config()
			relayout()
			queue_redraw()
		1:
			bgm_volume = _step_volume(bgm_volume)
			_apply_audio_buses()
			_save_config()
			relayout()
			queue_redraw()
		2:
			sfx_volume = _step_volume(sfx_volume)
			_apply_audio_buses()
			_save_config()
			relayout()
			queue_redraw()
		3:
			on_cancel()

func _step_volume(v: float) -> float:
	var pct := int(round(v * 10.0)) + 2
	if pct > 10:
		pct = 0
	return float(pct) / 10.0

func on_cancel() -> void:
	visible = false
	closed.emit()
