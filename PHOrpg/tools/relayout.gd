extends SceneTree

## 工程层重排方案：把平台摆到**树枝的上表面**上（设计口径：树枝自然是平台），
## 无枝可依的树干段用左右交替的梯子；门贴到最近平台的高度并夹在工程区边上；
## 落点贴着门；战斗触发器吸到最近平台的上表面（保证有地方站）。
## 只写方案 JSON，不直接改场景 —— 人先看图。
const PLAT_H := 40.0          ## 平台厚度
const LADDER := 220.0         ## 梯级间距（与旧图一致，跳跃能上）
const PLAT_W := 560.0         ## 平台宽度
const EDGE := 90.0            ## 门离边的距离

func _initialize() -> void:
	TreeSource._ensure()
	TreeSource.part = TreeSource.Part.STRUCTURE
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://tools/ref/maps_objects.json"))
	var out := {}
	var log := "地图            工程(px)      平台  门  落点  战斗\n"
	for id in TreeSource.PLAN_ORDER:
		var key := String(id).replace("lv0_", "")
		if key == "root":
			key = "tree_root"
		elif key == "lower":
			key = "tree_lower"
		var eng: Vector2i = TreeSource.MAP_ENG[id]
		var W := float(eng.x) * 12.0
		var H := float(eng.y) * 18.0
		var ctr: Vector2 = TreeSource.MAP_CENTER[id]
		var nodes: Array = data.get(key, {}).get("nodes", [])
		# --- 平台：自下而上的梯级，x 跟随最近的枝
		var plats := []
		var y := H - 120.0
		var flip := 0
		while y > 100.0:
			var lx := _branch_x_for(id, ctr, W, H, y, eng)
			var x := lx
			if x < 0.0:
				x = W * (0.30 if flip % 2 == 0 else 0.62)
				flip += 1
			var pw: float = min(PLAT_W, W - 80.0)
			x = clampf(x, pw * 0.5 + 20.0, W - pw * 0.5 - 20.0)
			# StaticRect 的 position 是**矩形中心**（world_rect = pos - size/2），不是左上角
			plats.append({"x": x, "y": y + PLAT_H * 0.5, "w": pw, "h": PLAT_H})
			y -= LADDER
		# --- 门：保留原有连接（target_map/target_spawn），只挪位置
		var doors := []
		var spawns := []
		var battles := []
		for n in nodes:
			var kind := String(n.get("kind", ""))
			var nm := String(n.get("name", ""))
			if kind == "portal":
				var nx: float = float(n.get("x", 0.0))
				var side := 0   # -1 左 / 1 右 / 0 上下
				if nx < W * 0.25:
					side = -1
				elif nx > W * 0.75:
					side = 1
				var dy := _snap_y(plats, float(n.get("y", H * 0.5)), H)
				var dx := nx
				if side < 0:
					dx = EDGE
				elif side > 0:
					dx = W - EDGE
				else:
					dx = clampf(nx, EDGE, W - EDGE)
				# 门也按"中心"，坐在平台面上
				doors.append({"name": nm, "x": dx, "y": dy - 40.0, "side": side})
			elif kind == "marker":
				spawns.append({"name": nm, "x": float(n.get("x", 0.0)), "y": float(n.get("y", 0.0))})
			elif kind.begins_with("battle"):
				battles.append({"name": nm, "x": float(n.get("x", 0.0)), "y": float(n.get("y", 0.0)), "w": float(n.get("w", 80.0)), "h": float(n.get("h", 700.0))})
		# 落点：贴到同名门的内侧
		for sp in spawns:
			var nm := String(sp["name"])
			for d in doors:
				if String(d["name"]).to_lower().contains(nm.to_lower()) or nm.to_lower().contains(String(d["name"]).to_lower()):
					sp["x"] = d["x"] + (28.0 if d["side"] <= 0 else -28.0)
					sp["y"] = d["y"]
		# 战斗：吸到最近平台上表面（框坐在面上）
		for b in battles:
			# 战斗框坐在平台面上：中心 = 面 - h/2
			b["y"] = _snap_y(plats, float(b["y"]), H) - float(b["h"]) * 0.5 - 20.0
		out[id] = {"eng": [eng.x, eng.y], "plats": plats, "doors": doors, "spawns": spawns, "battles": battles}
		log += "%-15s %4.0fx%-5.0f %4d %4d %5d %5d\n" % [id, W, H, plats.size(), doors.size(), spawns.size(), battles.size()]
	var f := FileAccess.open("res://tools/ref/relayout.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	var f2 := FileAccess.open("res://tools/ref/relayout.txt", FileAccess.WRITE)
	f2.store_string(log)
	f2.close()
	print("RELAYOUT_OK")
	quit()

## 工程区里 y 高度处，最近的枝的上表面 x（局部像素，局部 y 向下）。找不到返回 -1。
func _branch_x_for(id: String, ctr: Vector2, W: float, H: float, ly: float, eng: Vector2i) -> float:
	var best := -1.0
	var bestd := 1e9
	var stride := TreeSource.NSAMP + 1
	for i in range(TreeSource._nb):
		var dir := float(TreeSource._b_dir[i])
		var ln := float(TreeSource._b_len[i])
		for k in range(0, TreeSource.NSAMP + 1, 2):
			var u := float(k) / float(TreeSource.NSAMP)
			var bx := float(TreeSource.TRUNK_X) + dir * u * ln
			var by := float(TreeSource._b_cy[i * stride + k])
			var half := float(TreeSource._b_hw[i * stride + k])
			# 枝的上表面
			var sy := by - half
			# 树 -> 局部
			var tlx := (bx - ctr.x) * 12.0 + W * 0.5
			var tly := (sy - ctr.y) * 18.0 + H * 0.5
			if tlx < -40.0 or tlx > W + 40.0:
				continue
			var d: float = absf(tly - ly)
			if d < bestd and d < LADDER * 0.75:
				bestd = d
				best = tlx
	return best

## 把 y 吸到最近的平台上表面附近（找不到就原样）
func _snap_y(plats: Array, y: float, H: float) -> float:
	# 返回最近平台的**上表面**（= 中心 y - 半个厚），门/落点/战斗都落在这个面上
	var best := y
	var bd := 1e9
	for p in plats:
		var surf := float(p["y"]) - float(p["h"]) * 0.5
		var d: float = absf(surf - y)
		if d < bd:
			bd = d
			best = surf
	return best
