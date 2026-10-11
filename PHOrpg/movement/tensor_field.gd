class_name TensorField
extends Resource
## 阻力系数张量场：每个点可以有不同的各向异性与耦合。默认零（无阻力）。
## 继承本类实现 sample() 即可自定义。

func sample(_pos: Vector2) -> Mat2:
	return Mat2.zero()