class_name ShopFacade
extends Node2D
## 室外培训机构门店「纯字符画」立面（严格 12×18 字符格，零矢量框线，与大地图树体同一材质）。
## 原点 (0, 0) 严格贴合平台顶面中点。

const CELL_W := 12.0
const CELL_H := 18.0

## 16 列 × 7 行（192 × 126 px）纯字符门店立面
const ART := [
	"╔══════════════╗",
	"║▓▓★ 圆辅导 ★▓▓║",
	"╠══╤════════╤══╣",
	"║保│░░╔══╗░░│机║",
	"║过│░░║进║░░│构║",
	"║班│░░║门║░░│卷║",
	"╩══╧══╩══╩══╧══╩",
]

var _time: float = 0.0

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	var f := NpcVisual._font()
	var pulse := 0.5 + 0.5 * sin(_time * 2.6)
	var rows := ART.size()
	var cols := 16
	var x0 := -float(cols) * 0.5 * CELL_W
	var y0 := -float(rows) * CELL_H

	# 仅在门面内部铺一层极暗底色，避免背后树叶字符穿透门面文字
	draw_rect(Rect2(x0 + 4.0, y0 + 4.0, float(cols) * CELL_W - 8.0, float(rows) * CELL_H - 6.0), Color(0.05, 0.06, 0.11, 0.92), true)

	var col_frame := Color("#d8ccb4")
	var col_sign  := Color("#ff4f4f")
	var col_gold  := Color("#ffe054")
	var col_door  := Color(0.45, 0.96, 0.90, 0.82 + 0.18 * pulse)
	var col_glow  := Color(0.96, 0.97, 0.88, 0.72 + 0.20 * pulse)
	var col_win   := Color("#7eb8ff")

	for r in range(rows):
		var line: String = ART[r]
		var cx := x0
		var cy := y0 + float(r + 1) * CELL_H - 3.0
		for i in range(line.length()):
			var ch := line.substr(i, 1)
			var is_wide := ch.unicode_at(0) > 0x2E80
			var col := col_frame
			if r == 1:
				if ch == "▓":
					col = col_sign
				elif ch != "║":
					col = col_gold
			elif r >= 3 and r <= 5:
				if ch == "░":
					col = col_glow
				elif ch in ["╔", "╗", "═", "║"] and i >= 4 and i <= 11:
					col = col_door
				elif ch in ["进", "门"]:
					col = col_gold
				elif ch in ["保", "过", "班", "机", "构", "卷"]:
					col = col_win
			draw_string(f, Vector2(cx, cy), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
			cx += CELL_W * (2.0 if is_wide else 1.0)
