class_name MainMenu
extends Win95ListWindow
## 主界面（§2.10）：Win95 窗口。
##
## 标题直接用项目名（ProjectSettings），不自己编 —— 正式名要等你定。
## 按 §2.8：不显示关卡名。

signal new_game_requested()
signal continue_requested()
signal load_requested()
signal settings_requested()
signal quit_requested()

func _ready() -> void:
	super()
	title = String(ProjectSettings.get_setting("application/config/name", "PHO"))
	width = 460.0
	relayout()

func header_lines() -> Array:
	return [
		"移动/跳跃：WASD / 方向键   确认：Enter / Space / J",
		"交互：E   状态/键位：Q   取消/菜单：Esc / K",
	]

func rows() -> Array:
	var has := Progress.has_save()
	return [
		{"label": "开始新游戏", "enabled": true},
		{"label": "继续", "enabled": has},
		{"label": "读取存档", "enabled": true},
		{"label": "设置", "enabled": true},
		{"label": "退出", "enabled": true},
	]

func on_row(index: int) -> void:
	match index:
		0:
			new_game_requested.emit()
		1:
			continue_requested.emit()
		2:
			load_requested.emit()
		3:
			settings_requested.emit()
		4:
			quit_requested.emit()
