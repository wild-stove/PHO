class_name GlyphWarp
extends Resource
## 非线性形变：把网格局部坐标映射成"形变后的局部坐标 + 朝向 + 尺度"。
##
## 形变分三级，前两级不需要它：
##   1. 整体变换 —— GlyphGrid 自己的 Transform2D（含 shear）
##   2. 逐字变换 —— 由外观块改 scale/rot/skew
##   3. 非线性   —— 本类（弯曲、波浪、极坐标）
## 默认返回原值，所以没有形变时零成本。

## 返回 [Vector2 pos, float rot, float scale]
func warp(local: Vector2, _ctx: Dictionary) -> Array:
	return [local, 0.0, 1.0]