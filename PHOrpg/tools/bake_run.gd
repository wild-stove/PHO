extends SceneTree

func _initialize() -> void:
	var tag := {"区域": "AREA", "树干段": "TRNK", "树枝段": "TWIG", "侧枝房间": "ROOM"}
	var lines := "n  id                      kind   sprite[x,y,w,h]            eng[x,y,w,h]\n"
	for e in TreeSource.plan():
		var s: Rect2 = e["sprite"]
		var g: Rect2 = e["eng"]
		lines += "%2d %-22s %-5s  %6d,%6d,%4d,%4d   %6d,%6d,%4d,%4d\n" % [
			int(e["n"]), String(e["id"]), tag[String(e["kind"])],
			int(s.position.x), int(s.position.y), int(s.size.x), int(s.size.y),
			int(g.position.x), int(g.position.y), int(g.size.x), int(g.size.y)]
	lines += "trunk width by y: "
	for y in [0, 200, 400, 600, 800, 1000, 1200, 1400, 1600, 1800, 2000, 2039]:
		lines += "y%d=%d " % [y, TreeSource.trunk_half(float(y)) * 2]
	var f := FileAccess.open("res://tools/ref/plan_table.txt", FileAccess.WRITE)
	f.store_string(lines)
	f.close()
	print("TABLE_OK")
	quit()
