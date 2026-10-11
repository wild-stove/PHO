class_name GravityConstant
extends VectorField
## 常量重力场。做成顶层脚本（而不是内层类）是因为**内层类无法被 .tres 序列化** ——
## 凡是需要写进关卡数据的场，都必须是一文件一类的顶层脚本。

@export var accel: Vector2 = Vector2(0.0, 1400.0)

func _init(a: Vector2 = Vector2(0.0, 900.0)) -> void:
	accel = a

func sample(_pos: Vector2) -> Vector2:
	return accel
