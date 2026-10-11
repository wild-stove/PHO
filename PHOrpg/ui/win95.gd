class_name Win95
extends RefCounted
## Win95 自绘边框的**公共实现**。战斗菜单 / 血量窗口 / 主界面 / 存档选择画的是同一套东西。
##
## 静态方法，把 CanvasItem 传进来即可 —— 这样任何 Control 都能用，不用继承。

const FACE := Color("c0c0c0")
const LIGHT := Color("ffffff")
const HILIGHT := Color("dfdfdf")
const SHADOW := Color("808080")
const DARK := Color("000000")
const TITLE_BG := Color("000080")
const TITLE_TEXT := Color("ffffff")
const TEXT := Color("000000")
const TEXT_DISABLED := Color("8a8a8a")

## 拖动窗口时至少留在可视区内的部分
const KEEP_X := 48.0
const KEEP_Y := 24.0

static func raised(c: CanvasItem, r: Rect2, fill: Color = FACE) -> void:
	c.draw_rect(r, fill, true)
	var p := r.position
	var e := r.end
	c.draw_line(p, Vector2(e.x, p.y), LIGHT, 1.0)
	c.draw_line(p, Vector2(p.x, e.y), LIGHT, 1.0)
	c.draw_line(Vector2(p.x, e.y - 1.0), e - Vector2.ONE, DARK, 1.0)
	c.draw_line(Vector2(e.x - 1.0, p.y), e - Vector2.ONE, DARK, 1.0)
	var q := p + Vector2.ONE
	var f := e - Vector2.ONE
	c.draw_line(q, Vector2(f.x, q.y), HILIGHT, 1.0)
	c.draw_line(q, Vector2(q.x, f.y), HILIGHT, 1.0)
	c.draw_line(Vector2(q.x, f.y - 1.0), f - Vector2.ONE, SHADOW, 1.0)
	c.draw_line(Vector2(f.x - 1.0, q.y), f - Vector2.ONE, SHADOW, 1.0)

static func sunken(c: CanvasItem, r: Rect2, fill: Color = FACE) -> void:
	c.draw_rect(r, fill, true)
	var p := r.position
	var e := r.end
	c.draw_line(p, Vector2(e.x, p.y), SHADOW, 1.0)
	c.draw_line(p, Vector2(p.x, e.y), SHADOW, 1.0)
	c.draw_line(Vector2(p.x, e.y - 1.0), e - Vector2.ONE, LIGHT, 1.0)
	c.draw_line(Vector2(e.x - 1.0, p.y), e - Vector2.ONE, LIGHT, 1.0)
	var q := p + Vector2.ONE
	var f := e - Vector2.ONE
	c.draw_line(q, Vector2(f.x, q.y), DARK, 1.0)
	c.draw_line(q, Vector2(q.x, f.y), DARK, 1.0)
	c.draw_line(Vector2(q.x, f.y - 1.0), f - Vector2.ONE, HILIGHT, 1.0)
	c.draw_line(Vector2(f.x - 1.0, q.y), f - Vector2.ONE, HILIGHT, 1.0)

## 标题栏（导航蓝条 + 白字）
static func title_bar(c: CanvasItem, r: Rect2, text: String, font_size: int = 12) -> void:
	c.draw_rect(Rect2(r.position + Vector2(3.0, 3.0), r.size - Vector2(6.0, 5.0)), TITLE_BG, true)
	c.draw_string(ThemeDB.fallback_font, r.position + Vector2(8.0, r.size.y - 7.0), text,
		HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16.0, font_size, TITLE_TEXT)

static func focus_dotted(c: CanvasItem, r: Rect2) -> void:
	var dash := 3.0
	var x := r.position.x
	while x < r.end.x:
		c.draw_line(Vector2(x, r.position.y), Vector2(minf(x + dash, r.end.x), r.position.y), DARK, 1.0)
		c.draw_line(Vector2(x, r.end.y - 1.0), Vector2(minf(x + dash, r.end.x), r.end.y - 1.0), DARK, 1.0)
		x += dash * 2.0
	var y := r.position.y
	while y < r.end.y:
		c.draw_line(Vector2(r.position.x, y), Vector2(r.position.x, minf(y + dash, r.end.y)), DARK, 1.0)
		c.draw_line(Vector2(r.end.x - 1.0, y), Vector2(r.end.x - 1.0, minf(y + dash, r.end.y)), DARK, 1.0)
		y += dash * 2.0

## 把窗口夹在可视区内（拖拽后调用）
static func clamp_position(ctrl: Control, viewport: Vector2) -> void:
	ctrl.position.x = clampf(ctrl.position.x, KEEP_X - ctrl.size.x, viewport.x - KEEP_X)
	ctrl.position.y = clampf(ctrl.position.y, 0.0, viewport.y - KEEP_Y)

## 居中摆放
static func center_in(ctrl: Control, viewport: Vector2) -> void:
	ctrl.position = Vector2(maxf((viewport.x - ctrl.size.x) * 0.5, 0.0), maxf((viewport.y - ctrl.size.y) * 0.4, 0.0))
