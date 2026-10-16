class_name StaticRect
extends GlyphGrid
## 静态矩形碰撞体 —— **它自己也是可见的**。
##
## 为什么让碰撞体自己画：**外观和判定必须同一个来源**。
## 拆成两个节点就会漂 —— 判定改了、外观忘了改，玩家就会踩空、或撞上看不见的墙。
## 这里只有 size 一个数，判定（world_rect）和外观（下面的字符带）都从它算出来。
##
## 节点位置 = 矩形中心；size 运行时可改。判定在**世界坐标**里做，
## 和 AgentBody 的世界坐标积分一致。

## 和近景同一档字符格，平台的字符才和布景一个尺度。
const CELL := Vector2(12.0, 18.0)
const FONT_SIZE := 16
const BODY := "_"
## 画出来的线条比判定厚这么多倍 —— **只影响外观，不影响判定**（判定永远用 size）。
## 用户口径：「改贴图线条粗细，不改实际」。
const DRAW_MUL := 5

@export var size: Vector2 = Vector2(64.0, 32.0):
	set(v):
		size = v
		if is_inside_tree():
			rebuild()
@export var enabled: bool = true

func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	cell_size = CELL
	font_size = FONT_SIZE
	color = Color(0.62, 0.68, 0.60, 0.9)
	rebuild()

func world_rect() -> Rect2:
	return Rect2(global_position - size * 0.5, size)

## 按 size 铺一条字符带。判定改了它会跟着改 —— 这就是"同一个来源"的意思。
func rebuild() -> void:
	visible = enabled
	if not enabled:
		set_text([])
		return
	var n := maxi(1, int(round(size.x / CELL.x)))
	var m := maxi(1, int(round(size.y / CELL.y)))
	var mv := m * DRAW_MUL          # 画出来的行数（判定仍是 m 行）
	var lines: Array = []
	for r in range(mv):
		lines.append(BODY.repeat(n))
	set_text(lines)
	# 字符带**上缘与判定的上缘对齐**，多出来的厚度全部向下长（可站面不变）
	origin = Vector2(-float(n) * CELL.x * 0.5, -float(m) * CELL.y * 0.5)
