class_name Lv1HiddenWestPortal
extends Portal
## 虚功走廊西墙内嵌入口门：在隐藏线尚未锁定（Progress.lv1_route != "hidden"）前可返回阻尼平原；
## 一旦锁定 hidden，西门合拢不可返回。

func is_usable() -> bool:
	if Progress.lv1_route == "hidden":
		return false
	return super()
