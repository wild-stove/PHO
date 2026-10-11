class_name VanishingField
extends GlyphField
## 碎屑场：一套默认的「飞散 + 被阻力刹住 + 边落边散 + 乱码淡出」配方。
##
## 地图里放一个就够 —— 树消失、BOSS 碎裂、符号崩解都用它。
## 基础 GlyphField 是纯容器（motions/appearances 默认空），
## 所以直接往地图里放 GlyphField 会出现「粒子生了但不动」的静止假象。

@export var damping: float = 1.1
@export var gravity: float = 70.0

const SCRAMBLE_POOL := "!@#$%^&*()_+-=[]{};:,.<>?~"

func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	if motions.is_empty():
		motions = [
			GlyphMotions.Linear.new(),
			GlyphMotions.Drag.new(damping),
			GlyphMotions.Gravity.new(Vector2(0.0, gravity)),
		]
	if appearances.is_empty():
		appearances = [
			GlyphAppearances.Shrink.new(1.0, 0.4),
			GlyphAppearances.Scramble.new(SCRAMBLE_POOL, 0.25, 12.0),
			GlyphAppearances.Fade.new(),
		]
