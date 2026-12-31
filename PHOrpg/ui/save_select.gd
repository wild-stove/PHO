class_name SaveSelect
extends Win95ListWindow
## 槽位窗口 —— **读取**与**存档**共用同一个类，靠 mode 区分。
##
## 读取：主界面的「读取存档」、死亡演出之后。
## 存档：站在存档点里按 E（见 SavePoint / SaveUI）。
##
## 槽位只服务于「战斗密集时的玩家状态」（Lv1-修正 第 8 条），所以只显示最能帮玩家
## 认出「打到哪了」的最少信息。

enum Mode { LOAD, SAVE }

signal slot_chosen(slot: int)
signal cancelled()

## 由场景在 _ready 之前设置
@export var mode: int = Mode.LOAD

## 摘要来源。默认走 Progress 全局；测试可以注入，避免依赖编辑器里的脚本缓存。
var summary_source: Callable = Callable()

var summaries: Array = []

func _ready() -> void:
	super()
	title = "读取存档" if mode == Mode.LOAD else "存档"
	width = 620.0
	relayout()

func refresh() -> void:
	summaries = []
	if summary_source.is_valid():
		summaries = summary_source.call()
	else:
		summaries = Progress.slot_summaries()
	open()
	# 改善体验：默认把光标停留在上一次读/存的槽位，避免按太快误覆盖错槽
	var last_slot := Progress.current_slot
	if last_slot >= 0 and last_slot < Progress.SLOT_COUNT and row_enabled(last_slot):
		cursor = last_slot
		queue_redraw()

func header_lines() -> Array:
	return ["选择一个槽位读取"] if mode == Mode.LOAD else ["存到哪个槽位？"]

## 行数**只由 SLOT_COUNT 决定** —— 就算摘要没取到，也必须显示「（空）」槽位行，
## 而不是退化成一个只有「返回」的窗口（那是查不出问题的坏状态）。
func rows() -> Array:
	var out: Array = []
	var n := Progress.SLOT_COUNT
	for i in range(n):
		var s: Dictionary = summaries[i] if i < summaries.size() else {}
		var exists := bool(s.get("exists", false))
		var label := "槽位 %d    （空）" % (i + 1)
		if exists:
			label = "槽位 %d    %s    理解 %d    函数 %d    %s" % [
				i + 1, String(s.get("map", "")), int(s.get("understood", 0)),
				int(s.get("functions", 0)), String(s.get("saved_at", ""))]
		# 读档只能选有内容的槽；存档所有槽都能选（空的新建、有内容的覆盖）
		var enabled := exists if mode == Mode.LOAD else true
		out.append({"label": label, "enabled": enabled})
	out.append({"label": "← 返回", "enabled": true})
	return out

func on_row(index: int) -> void:
	if index >= summaries.size():
		cancelled.emit()
		return
	slot_chosen.emit(index)

## Esc 等同于选「← 返回」
func on_cancel() -> void:
	cancelled.emit()
