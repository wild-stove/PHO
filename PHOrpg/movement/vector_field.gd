class_name VectorField
extends Resource
## 矢量场：每个点各自的重力大小与方向。默认零场。
## 继承本类实现 sample() 即可自定义（例如"所有力都指向这棵树"）。

func sample(_pos: Vector2) -> Vector2:
	return Vector2.ZERO