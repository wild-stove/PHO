extends SceneTree

## 近景叠加层校验。三条线：
##   ① 平铺/相位/补空/覆盖的手算用例
##   ② 与浏览器编辑器 gridOf() 的**交叉比对** —— 打印同一输入的完整网格，由 Node 侧比对
##   ③ 说明：这里跑的是游戏侧真实代码 ⟨NearOverlay⟩
const STYLE_TILE := {"name": "tile", "cells": ["ab", "cd"]}
const STYLE_TALL := {"name": "tall", "cells": ["ab", "cd", "e"]}

func _fresh() -> Array:
	var a: Array = []
	for y in 12:
		var s := ""
		for x in 12:
			s += "."
		a.append(s)
	return a

func _grid(lines: Array) -> Array:
	var g: Array = []
	for l in lines:
		g.append(NearOverlay.chars_of(String(l)))
	return g

func _initialize() -> void:
	var ov := NearOverlay.new()
	ov.styles = {"tile": STYLE_TILE, "tall": STYLE_TALL}
	var checks := {}

	# ① 正向起手 (1,1)，2格周期：a b a / c d c
	var lines := _fresh()
	ov.ops = [{"style": "tile", "x": 1, "y": 1, "w": 5, "h": 4}]
	ov.cells = []
	ov.apply(lines)
	var g := _grid(lines)
	checks["origin"] = String(g[1][1]) == "a"
	checks["tile_x"] = String(g[1][3]) == "a"
	checks["tile_y"] = String(g[2][1]) == "c"
	checks["wrap_2d"] = String(g[2][3]) == "c"
	checks["outside"] = String(g[0][0]) == "."

	# ② 反向起手：矩形 (4..7)，原点 = 按下角 (7,7)
	lines = _fresh()
	ov.ops = [{"style": "tile", "x": 4, "y": 4, "w": 4, "h": 4, "ax": 7, "ay": 7}]
	ov.apply(lines)
	g = _grid(lines)
	checks["rev_rect_tl_from_x_y"] = String(g[4][4]) == "a"     # 左上角就是相位原点
	checks["rev_x_phase"] = String(g[4][5]) == "b"     # g[y][x]
	checks["rev_y_phase"] = String(g[5][4]) == "c"
	checks["rev_2d"] = String(g[5][5]) == "d"
	checks["rev_outside"] = String(g[3][3]) == "."
	checks["ax_ignored"] = String(g[7][7]) == "d"               # 若还读 ax/ay 这里会变成别的

	# ③ 短行补空：3 行样式第 3 行只有 1 个字符
	lines = _fresh()
	ov.ops = [{"style": "tall", "x": 2, "y": 2, "w": 3, "h": 3}]
	ov.apply(lines)
	g = _grid(lines)
	checks["short_pad"] = String(g[4][3]) == " "
	checks["short_ok"] = String(g[4][2]) == "e"

	# ④ 画笔覆盖在样式之上；空叠加层不动
	ov.cells = [[7, 7, "@", "#8fe3ff"]]
	ov.apply(lines)
	g = _grid(lines)
	checks["brush_on_top"] = String(g[7][7]) == "@"
	# ⑤ 分色：apply 要返回改动格子 + 颜色
	lines = _fresh()
	ov.ops = [{"style": "tile", "x": 1, "y": 1, "w": 2, "h": 2, "color": "#c8b6ff"}]
	ov.cells = [[5, 5, "%", "#ff9ec4"]]
	var tinted: Array = ov.apply(lines)
	var has_style_color := false
	var has_cell_color := false
	for t in tinted:
		if String(t[2]) == "a" and t[3] == Color("#c8b6ff"):
			has_style_color = true
		if String(t[2]) == "%" and t[3] == Color("#ff9ec4"):
			has_cell_color = true
	checks["tint_style"] = has_style_color
	checks["tint_cell"] = has_cell_color
	checks["tint_count"] = tinted.size() == 2 * 2 + 1
	var before := String(lines[0])
	NearOverlay.new().apply(lines)
	checks["empty_noop"] = String(lines[0]) == before

	var ok := true
	var bad: Array = []
	for k in checks.keys():
		if not bool(checks[k]):
			ok = false
			bad.append(k)
	print("NEAR_OVERLAY ok=%s bad=%s" % [ok, JSON.stringify(bad)])

	# ② 交叉比对用网格：固定输入 -> 完整输出，交给 Node 侧用编辑器算法算一遍比对
	var lines2 := _fresh()
	ov.ops = [{"style": "tile", "x": 3, "y": 2, "w": 6, "h": 5},
		{"style": "tall", "x": 9, "y": 8, "w": 3, "h": 3, "ax": 9, "ay": 8},
		{"style": "tile", "x": 0, "y": 9, "w": 4, "h": 3, "ax": 2, "ay": 11}]
	ov.cells = [[1, 1, "#"], [10, 10, "&"]]
	ov.apply(lines2)
	var out := ""
	for l in lines2:
		out += String(l) + "\n"
	print("NEAR_GRID_BEGIN")
	print(out)
	print("NEAR_GRID_END")
	quit()
