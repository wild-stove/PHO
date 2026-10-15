extends SceneTree

## 实装校验：每张地图场景的近景必须是 tree_mode，网格 = 工程 + 一屏，位置 = 居中对齐公式，
## 且 window_for 的窗口中心 == MAP_CENTER（工程区中心落在用户定稿的中心点上）。
const ENG := {
	"lv0_root": Vector2i(200, 40), "lv0_trunk_low": Vector2i(60, 80), "lv0_lower": Vector2i(75, 120),
	"lv0_trunk_mid": Vector2i(60, 100), "lv0_mid": Vector2i(75, 140), "lv0_trunk_high": Vector2i(60, 120),
	"lv0_upper": Vector2i(133, 80), "lv0_twig_matrix": Vector2i(117, 40), "lv0_twig_grad": Vector2i(117, 40),
	"lv0_twig_epsdelta": Vector2i(117, 40), "lv0_twig_contour": Vector2i(117, 40),
	"lv0_branch_matrix": Vector2i(75, 40), "lv0_branch_grad": Vector2i(75, 40),
	"lv0_branch_epsdelta": Vector2i(75, 40), "lv0_branch_contour": Vector2i(75, 40),
}
const FILE := {"lv0_root": "tree_root", "lv0_lower": "tree_lower"}

func _initialize() -> void:
	TreeSource._ensure()
	var bad := 0
	var out := ""
	for id in ENG.keys():
		var f: String = FILE.get(id, String(id).replace("lv0_", ""))
		var ps: PackedScene = load("res://maps/%s.tscn" % f)
		var inst := ps.instantiate()
		var scen: Node = null
		for c in inst.get_children():
			if c.get_script() != null and String(c.get_script().get_global_name()) == "Scenery":
				scen = c
		var msg := ""
		if scen == null:
			msg = "没有 Scenery"
		else:
			var eng: Vector2i = ENG[id]
			var sw := eng.x + TreeSource.SCREEN_COLS
			var sh := eng.y + TreeSource.SCREEN_ROWS
			var px := float(eng.x) * 6.0
			var py := (float(sh) - 1.0 - float(sh - eng.y) * 0.5) * 18.0
			if not scen.tree_mode:
				msg += "没开 tree_mode "
			if String(scen.tree_map_id) != id:
				msg += "tree_map_id=%s " % scen.tree_map_id
			if scen.grid_cols != sw or scen.grid_rows != sh:
				msg += "grid=%dx%d 应为 %dx%d " % [scen.grid_cols, scen.grid_rows, sw, sh]
			if absf(scen.position.x - px) > 0.5 or absf(scen.position.y - py) > 0.5:
				msg += "pos=%s 应为 (%.0f,%.0f) " % [scen.position, px, py]
			var w := TreeSource.window_for(id, sw, sh)
			var ctr := w.position + w.size * 0.5
			var mc: Vector2 = TreeSource.MAP_CENTER[id]
			if ctr.distance_to(mc) > 0.75:
				msg += "窗口中心 %s != MAP_CENTER %s " % [ctr, mc]
		if msg != "":
			bad += 1
		out += "%-20s %s\n" % [id, "OK" if msg == "" else msg]
		inst.free()
	var fh := FileAccess.open("res://tools/ref/wire_check.txt", FileAccess.WRITE)
	fh.store_string(out)
	fh.close()
	print("WIRE_CHECK bad=", bad, " of ", ENG.size())
	quit()
