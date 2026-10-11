class_name GlyphSeeder
extends Resource
## 初态层：决定粒子出生时的位置偏移、初速度与出生延迟。
## 与运动层分开，是因为"怎么散开"和"怎么飞"是两个正交问题。

func seed(_p: GlyphParticle, _index: int, _total: int, _ctx: Dictionary) -> void:
	pass

## 确定性 [0,1) 随机：同一个 (seed_value, salt) 永远得到同一个数。
## 不用 RandomNumberGenerator —— 几万个粒子不能各建一个 RNG，且我们要可复现。
static func rand01(seed_value: int, salt: int = 0) -> float:
	var x: int = (seed_value * 73856093) ^ (salt * 19349663)
	x = (x ^ (x >> 13)) * 1274126177
	x = x ^ (x >> 16)
	return float(absi(x) % 100003) / 100003.0

## 对称抖动 [-1,1)
static func rand11(seed_value: int, salt: int = 0) -> float:
	return rand01(seed_value, salt) * 2.0 - 1.0