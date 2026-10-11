class_name Mat2
extends RefCounted
## 2x2 张量。见 mul / eigen_symmetric / exp_decay。

var xx: float
var xy: float
var yx: float
var yy: float

func _init(p_xx: float = 0.0, p_xy: float = 0.0, p_yx: float = 0.0, p_yy: float = 0.0) -> void:
	xx = p_xx
	xy = p_xy
	yx = p_yx
	yy = p_yy

static func zero() -> Mat2:
	return Mat2.new()

static func identity() -> Mat2:
	return Mat2.new(1.0, 0.0, 0.0, 1.0)

static func isotropic(k: float) -> Mat2:
	return Mat2.new(k, 0.0, 0.0, k)

static func diagonal(kx: float, ky: float) -> Mat2:
	return Mat2.new(kx, 0.0, 0.0, ky)

func mul(v: Vector2) -> Vector2:
	return Vector2(xx * v.x + xy * v.y, yx * v.x + yy * v.y)

func mul_mat(o: Mat2) -> Mat2:
	return Mat2.new(
		xx * o.xx + xy * o.yx, xx * o.xy + xy * o.yy,
		yx * o.xx + yy * o.yx, yx * o.xy + yy * o.yy)

func add(o: Mat2) -> Mat2:
	return Mat2.new(xx + o.xx, xy + o.xy, yx + o.yx, yy + o.yy)

func scaled(k: float) -> Mat2:
	return Mat2.new(xx * k, xy * k, yx * k, yy * k)

func transpose() -> Mat2:
	return Mat2.new(xx, yx, xy, yy)

func symmetric_part() -> Mat2:
	var m := (xy + yx) * 0.5
	return Mat2.new(xx, m, m, yy)

func is_symmetric(tol: float = 1e-6) -> bool:
	return absf(xy - yx) <= tol

func det() -> float:
	return xx * yy - xy * yx

func trace() -> float:
	return xx + yy

func lerp_to(other: Mat2, t: float) -> Mat2:
	return Mat2.new(
		lerpf(xx, other.xx, t), lerpf(xy, other.xy, t),
		lerpf(yx, other.yx, t), lerpf(yy, other.yy, t))

func to_array() -> Array:
	return [xx, xy, yx, yy]

func eigen_symmetric() -> Vector3:
	var a := xx
	var b := (xy + yx) * 0.5
	var c := yy
	var half := (a + c) * 0.5
	var rad := sqrt(maxf((a - c) * (a - c) * 0.25 + b * b, 0.0))
	var theta := 0.5 * atan2(2.0 * b, a - c)
	return Vector3(half + rad, half - rad, theta)

func exp_decay(dt: float) -> Mat2:
	if dt == 0.0:
		return Mat2.identity()
	if is_symmetric():
		var e := eigen_symmetric()
		var l1: float = e.x
		var l2: float = e.y
		var t: float = e.z
		var e1 := exp(-l1 * dt)
		var e2 := exp(-l2 * dt)
		var ct := cos(t)
		var st := sin(t)
		var off := (e1 - e2) * ct * st
		return Mat2.new(e1 * ct * ct + e2 * st * st, off, off, e1 * st * st + e2 * ct * ct)
	return _exp_decay_general(dt)

func _exp_decay_general(dt: float) -> Mat2:
	var m := Mat2.new(-xx * dt, -xy * dt, -yx * dt, -yy * dt)
	var norm := maxf(absf(m.xx) + absf(m.xy), absf(m.yx) + absf(m.yy))
	var squarings := 0
	while norm > 0.5 and squarings < 24:
		m = m.scaled(0.5)
		norm *= 0.5
		squarings += 1
	var result := Mat2.identity()
	var term := Mat2.identity()
	for i in range(1, 7):
		term = term.mul_mat(m).scaled(1.0 / float(i))
		result = result.add(term)
	for _i in range(squarings):
		result = result.mul_mat(result)
	return result
