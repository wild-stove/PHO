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
	relayout()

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
