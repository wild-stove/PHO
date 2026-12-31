class_name Lv1ShopExitPortal
extends Portal
## 「质心」商店唯一南门：严格按已锁定的 Progress.lv1_route 决定回程地图，彻底杜绝串线。
## - lv1_route == "main"   -> lv1_hub_shop (from_shop)
## - lv1_route == "hidden" -> lv1_h_corr   (from_shop)
## 若目标图尚未注册（开发期 / 控制台直跳测试），自动回退到 fallback_map。

@export var fallback_map: String = "lv1_plain"
@export var fallback_spawn: String = "from_entry"

func is_usable() -> bool:
	return enabled

func resolve_destination() -> Dictionary:
	var target := Progress.lv1_shop_return_target()
	var m := String(target.get("map", ""))
	var sp := String(target.get("spawn", "from_shop"))
	if map_manager != null and map_manager.get("registry") != null:
		var reg: Variant = map_manager.get("registry")
		if reg != null and bool(reg.call("has_map", m)):
			return {"map": m, "spawn": sp}
	return {"map": fallback_map, "spawn": fallback_spawn}
