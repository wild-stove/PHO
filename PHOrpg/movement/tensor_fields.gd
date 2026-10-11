class_name TensorFields
extends RefCounted
## 内置阻力张量场。
##
## 所谓"张量"在这里的实际含义：
##   - Isotropic：各向同性，和标量阻力一样
##   - Diagonal(kx, ky)：沿 x / y 阻力不同（例如沿地面滑得远、横向很黏）
##   - Full(...)：带耦合 —— 沿 x 运动会produce 沿 y 的阻力，反之亦然

class Zero extends TensorField:
	func sample(_pos: Vector2) -> Mat2:
		return Mat2.zero()

class Isotropic extends TensorField:
	var k: float
	func _init(damping: float = 0.0) -> void:
		k = damping
	func sample(_pos: Vector2) -> Mat2:
		return Mat2.isotropic(k)

class Diagonal extends TensorField:
	var kx: float
	var ky: float
	func _init(damping_x: float = 0.0, damping_y: float = 0.0) -> void:
		kx = damping_x
		ky = damping_y
	func sample(_pos: Vector2) -> Mat2:
		return Mat2.diagonal(kx, ky)

## 完整张量（常量）。
class Full extends TensorField:
	var tensor: Mat2
	func _init(t: Mat2 = null) -> void:
		tensor = t if t != null else Mat2.zero()
	func sample(_pos: Vector2) -> Mat2:
		return tensor