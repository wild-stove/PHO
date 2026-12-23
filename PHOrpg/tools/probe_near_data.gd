extends SceneTree

## 近景数据自检：每张图引用了哪些样式、哪些**缺定义**（缺了就不会画）。
func _initialize() -> void:
	var dir := "res://data/near/"
	var styles := NearOverlay.load_styles()
	var files: Array = []
	var d := DirAccess.open(dir)
	if d != null:
		for f in d.get_files():
			if f.ends_with(".json") and f != "styles.json" and f != "colors.json":
				files.append(f)
	files.sort()
	var total_ops := 0
	var missing_all := {}
	print("NEAR_DATA styles.json 定义数=%d，有叠加数据的图=%d" % [styles.size(), files.size()])
	for f in files:
		var v: Variant = JSON.parse_string(FileAccess.open(dir + f, FileAccess.READ).get_as_text())
		if not (v is Dictionary):
			print("  " + f + " 解析失败")
			continue
		for key in (v as Dictionary).keys():
			var body: Dictionary = (v as Dictionary)[key]
			var s2: Dictionary = styles.duplicate()
			for k in body.get("_styles", {}).keys():
				s2[k] = body["_styles"][k]
			var ops: Array = body.get("ops", [])
			total_ops += ops.size()
			var miss: Array = []
			for op in ops:
				var id := String((op as Dictionary).get("style", ""))
				if not s2.has(id) and not miss.has(id):
					miss.append(id)
					missing_all[id] = int(missing_all.get(id, 0)) + 1
			print("  %-22s ops=%-3d cells=%-4d 自带样式=%-2d 缺失=%s" % [f, ops.size(), body.get("cells", []).size(), body.get("_styles", {}).size(), "无" if miss.is_empty() else str(miss)])
	print("NEAR_DATA 合计 ops=%d；缺失样式 %d 种：%s" % [total_ops, missing_all.size(), JSON.stringify(missing_all)])
	quit()
