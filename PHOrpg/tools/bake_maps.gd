extends SceneTree

## 实装校验图：每张地图 = 树的裁剪窗口 + 工程区框 + 场景里已有的判定框/门/落点。
## 不改任何场景，只出图给人看对齐（先出图再定碰撞位置 —— 用户定的流程）。
## 对齐公式（从 trunk_low 反推并验证）：
##   贴图 = 工程 + 一屏；工程**居中嵌在贴图里** -> 工程区中心 = TreeSource.MAP_CENTER。
##   于是 Scenery.position = (工程宽*6, (贴图高-1-(贴图高-工程高)/2)*18)。
const PX := 2.0

func _initialize() -> void:
	TreeSource._ensure()
	TreeSource.part = TreeSource.Part.STRUCTURE
	var txt := FileAccess.get_file_as_string("res://tools/ref/maps_objects.json")
	var data = JSON.parse_string(txt)
	var done := []
	for map_id in TreeSource.PLAN_ORDER:
		var key := String(map_id).replace("lv0_", "")
		# 场景文件名与 map_id 不总是同名：root -> tree_root、lower -> tree_lower
		if key == "root":
			key = "tree_root"
		elif key == "lower":
			key = "tree_lower"
		if not TreeSource.MAP_ENG.has(map_id):
			continue
		var eng: Vector2i = TreeSource.MAP_ENG[map_id]
		var spr := Vector2i(eng.x + TreeSource.SCREEN_COLS, eng.y + TreeSource.SCREEN_ROWS)
		var w := TreeSource.window_for(map_id, spr.x, spr.y)
		var iw := int(spr.x * PX)
		var ih := int(spr.y * PX)
		var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.05, 0.06, 0.06, 1.0))
		for r in range(spr.y):
			for c in range(spr.x):
				var ch := TreeSource.char_at(w.position.x + float(c), w.position.y + float(r))
				var k := _ink(ch)
				if k > 0.0:
					img.fill_rect(Rect2i(int(c * PX), int(r * PX), int(PX), int(PX)),
						Color(0.26 + 0.34 * k, 0.36 + 0.34 * k, 0.32 + 0.28 * k, 1.0))
		# 编辑器要的是**干净底图**（只有树），框由编辑器自己画；下面那张带框的留作实装校验图。
		img.save_png("res://tools/ref/map_%s_clean.png" % key)
		var mx := float(spr.x - eng.x) * 0.5
		var my := float(spr.y - eng.y) * 0.5
		_frame(img, Rect2i(int(mx * PX), int(my * PX), int(eng.x * PX), int(eng.y * PX)), Color(0.5, 1.0, 0.5, 0.9))
		var objs = data.get(key, {}).get("nodes", []) if data.has(key) else []
		for n in objs:
			var kind := String(n.get("kind", ""))
			if kind == "map_root":
				continue
			var col := Color(1.0, 0.6, 0.2, 0.95)
			if kind == "portal":
				col = Color(0.4, 0.8, 1.0, 0.95)
			elif kind == "marker":
				col = Color(1.0, 1.0, 1.0, 0.8)
			# 场景里 position 是**矩形中心**（StaticRect.world_rect = pos - size/2）
			var cx := (mx + float(n.get("x", 0.0)) / 12.0) * PX
			var cy := (my + float(n.get("y", 0.0)) / 18.0) * PX
			var bw := maxf(2.0, float(n.get("w", 0.0)) / 12.0 * PX)
			var bh := maxf(2.0, float(n.get("h", 0.0)) / 18.0 * PX)
			_frame(img, Rect2i(int(cx - bw * 0.5), int(cy - bh * 0.5), int(bw), int(bh)), col)
		var path := "res://tools/ref/map_%s.png" % key
		img.save_png(path)
		done.append({"id": map_id, "sprite": spr, "window": [w.position.x, w.position.y], "objs": objs.size(), "path": path})
	var f := FileAccess.open("res://tools/ref/map_bakes.txt", FileAccess.WRITE)
	var out := "地图          贴图     窗口左上        物体\n"
	for d in done:
		out += "%-18s %3dx%-3d (%.0f,%.0f)   %d\n" % [d["id"], d["sprite"].x, d["sprite"].y, d["window"][0], d["window"][1], d["objs"]]
	f.store_string(out)
	f.close()
	print("MAPS_OK ", done.size())
	quit()

func _frame(img: Image, r: Rect2i, c: Color) -> void:
	for x in range(r.position.x, r.position.x + r.size.x):
		for y in [r.position.y, r.position.y + r.size.y - 1]:
			if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
				img.set_pixel(x, y, c)
	for y in range(r.position.y, r.position.y + r.size.y):
		for x in [r.position.x, r.position.x + r.size.x - 1]:
			if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
				img.set_pixel(x, y, c)

func _ink(c: String) -> float:
	for tbl in [ArtPalette.FILL, ArtPalette.LEAF, ArtPalette.BARK]:
		for e in tbl:
			if String(e[0]) == c:
				return float(e[1])
	return 0.5 if c != " " else 0.0
