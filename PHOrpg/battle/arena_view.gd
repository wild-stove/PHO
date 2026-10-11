class_name ArenaView
extends Node2D
## 战场可视：外框 + 行动碎片。数据全部从 BattleSession 读，自己不做判定。

var session: BattleSession
var arena: Rect2 = Rect2(190.0, 130.0, 900.0, 470.0)

func set_arena(r: Rect2) -> void:
	arena = r
	queue_redraw()

func set_session(s: BattleSession) -> void:
	session = s
	queue_redraw()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	draw_rect(arena, Color(0.5, 0.56, 0.66, 0.9), false, 2.0)
	if session == null:
		return
	for f in session.fragments:
		if f.taken:
			continue
		var c := Color(1.0, 0.85, 0.3)
		draw_circle(f.pos, f.radius, Color(c.r, c.g, c.b, 0.14))
		draw_arc(f.pos, f.radius, 0.0, TAU, 24, c, 1.0)
		draw_char(ThemeDB.fallback_font, f.pos + Vector2(-5.0, 6.0), f.ch, 16, c)
