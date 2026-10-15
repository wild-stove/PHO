extends SceneTree

## 量一下"地图局部坐标"和"近景字符网格"的对应关系：
## 程序化图（grid = 工程尺寸）和树窗口图（grid = 工程 + 一屏）各是什么原点。
func _initialize() -> void:
	for f in ["res://maps/tree_lower.tscn", "res://maps/trunk_low.tscn"]:
		var ps: PackedScene = load(f)
		var inst := ps.instantiate()
		var scen: Node = null
		var rect: Node = null
		for c in inst.get_children():
			if c.get_script() != null and String(c.get_script().get_global_name()) == "Scenery":
				scen = c
			if c.get_script() != null and String(c.get_script().get_global_name()) == "StaticRect":
				if rect == null:
					rect = c
		print("== ", f)
		if scen != null:
			print("   Scenery pos=", scen.position, " origin=", scen.origin, " grid=", scen.grid_cols, "x", scen.grid_rows, " cell=", scen.cell_size, " tree_mode=", scen.tree_mode)
			var w := TreeSource.window_for(String(scen.tree_map_id), scen.grid_cols, scen.grid_rows) if scen.tree_mode else Rect2()
			if scen.tree_mode:
				print("   window=", w)
		if rect != null:
			print("   first StaticRect pos=", rect.position, " size=", rect.size)
		inst.free()
	quit()
