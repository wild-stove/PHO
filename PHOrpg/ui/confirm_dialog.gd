class_name ConfirmDialog
extends Win95ListWindow
## Win95 风格的「是 / 否」确认框。**按钮横排** —— 更像真的 Win95 对话框。
##
## 复用了列表窗口底座：方向键左右不管用（横排），但上下 + 回车 + 鼠标点击都能选。

signal confirmed()
signal declined()

@export var message: String = "确定要退出到主界面吗？"

func _ready() -> void:
	super()
	title = "确认"
	width = 360.0
	relayout()

## 带文案打开
func open_with(text: String = "") -> void:
	if text != "":
		message = text
	open()

func header_lines() -> Array:
	return [message]

func rows() -> Array:
	return [
		{"label": "是", "enabled": true},
		{"label": "否", "enabled": true},
	]

## 两个按钮横排：左「是」右「否」
func row_rect(i: int) -> Rect2:
	var btn_w := (size.x - PAD * 3.0) * 0.5
	var y := TITLE_H + PAD + float(header_lines().size()) * HEADER_H
	return Rect2(PAD + float(i) * (btn_w + PAD), y, btn_w, ROW_H)

## 横排时高度只算一行按钮
func relayout() -> void:
	var head := float(header_lines().size()) * HEADER_H
	size = Vector2(width, TITLE_H + PAD * 2.0 + head + ROW_H + PAD)
	queue_redraw()

func on_row(index: int) -> void:
	if index == 0:
		confirmed.emit()
	else:
		declined.emit()

## Esc = 否（不退出）
func on_cancel() -> void:
	declined.emit()
