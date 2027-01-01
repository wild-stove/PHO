class_name Lv1BushPortal
extends Portal
## 第 1 关阻尼平原「枯树草丛缝隙」隐藏线入口传送门：
## 一旦主线锁定（Progress.lv1_route == "main"），草丛完全合拢，彻底禁止半路切入隐藏线。

func is_usable() -> bool:
	if Progress.lv1_route == "main":
		return false
	return super()
