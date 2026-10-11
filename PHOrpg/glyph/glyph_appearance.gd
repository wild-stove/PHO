class_name GlyphAppearance
extends Resource
## 外观层：透明度 / 缩放 / 旋转 / 换字 随时间的演化。
## 与运动层的分工：它决定"看起来怎样"，绝不碰 pos / vel。

func apply(_p: GlyphParticle, _dt: float, _ctx: Dictionary) -> void:
	pass