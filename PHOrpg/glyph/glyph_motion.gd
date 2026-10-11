class_name GlyphMotion
extends Resource
## 运动层基类 —— "受控自由移动"的扩展点。
##
## 契约：每帧对每个粒子调用一次 apply()。只允许改 p 的 vel / pos / rot / scale / skew，
## 不碰渲染，也不假设网格存在。多个 motion 叠加时按数组顺序依次执行。
##
## 扩展方式：继承本类实现 apply()，挂到 GlyphField.motions 即可，不需要改其它文件。
## 这就是为什么它是"受控自由移动"而不是一组固定枚举 —— 枚举加不出新组合。

func apply(_p: GlyphParticle, _dt: float, _ctx: Dictionary) -> void:
	pass

## ctx 里约定可用的键（缺省时各 motion 自行兜底）：
##   "center": Vector2  战场/爆心中心
##   "target": Vector2  追踪目标（玩家、果实…）
##   "normal": Vector2  网格局部朝向
##   "time":   float    全局时间
##   "field":  Node     GlyphField 本体（需要查询外部状态时）
static func ctx_vec(ctx: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var v: Variant = ctx.get(key, null)
	return v if v is Vector2 else fallback