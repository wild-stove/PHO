extends SceneTree

func _initialize() -> void:
	var tag := {"区域": "AREA", "树干段": "TRNK", "树枝段": "TWIG", "侧枝房间": "ROOM"}
	var old := {
		"lv0_root": Vector2(2799.5, 2000.0), "lv0_trunk_low": Vector2(2799.5, 1748.0),
		"lv0_twig_matrix": Vector2(553.0, 1844.0), "lv0_branch_matrix": Vector2(124.0, 2062.0),
		"lv0_lower": Vector2(2800.0, 1457.0), "lv0_twig_epsdelta": Vector2(4563.0, 1634.0),
		"lv0_branch_epsdelta": Vector2(4850.0, 1761.0), "lv0_trunk_mid": Vector2(2799.5, 1155.0),
		"lv0_mid": Vector2(2800.0, 844.0), "lv0_twig_grad": Vector2(1510.0, 860.0),
		"lv0_branch_grad": Vector2(1300.0, 929.0), "lv0_trunk_high": Vector2(2799.5, 522.0),
		"lv0_twig_contour": Vector2(3539.0, 559.0), "lv0_branch_contour": Vector2(3660.0, 581.0),
		"lv0_upper": Vector2(2800.0, 231.0)}
	var lines := "n  id                    kind  center[x,y]        sprite[x,y,w,h]        move[dX,dY]\n"
	for e in TreeSource.plan():
		var s: Rect2 = e["sprite"]
		var id := String(e["id"])
		var c: Vector2 = TreeSource.MAP_CENTER[id]
		var o: Vector2 = old[id]
		lines += "%2d %-21s %-4s %6d,%6d   %6d,%6d,%4d,%4d   %+5d,%+5d\n" % [
			int(e["n"]), id, tag[String(e["kind"])], int(c.x), int(c.y),
			int(s.position.x), int(s.position.y), int(s.size.x), int(s.size.y),
			int(c.x - o.x), int(c.y - o.y)]
	# 侧枝图中心离枝中心线的纵向距离（看有没有飘在枝外）
	for e in TreeSource.plan():
		var id2 := String(e["id"])
		if not TreeSource.SIDE_BRANCH.has(id2):
			continue
		var bi: int = TreeSource.SIDE_BRANCH[id2]
		var c2: Vector2 = TreeSource.MAP_CENTER[id2]
		var u := ((c2.x - 2800.0) * TreeSource._b_dir[bi] - 0.0) / TreeSource._b_len[bi]
		u = clampf(u, 0.0, 1.0)
		var f := u * float(TreeSource.NSAMP)
		var k := clampi(int(f), 0, TreeSource.NSAMP - 1)
		var fr := f - float(k)
		var bl := bi * (TreeSource.NSAMP + 1) + k
		var cy := TreeSource._b_cy[bl] * (1.0 - fr) + TreeSource._b_cy[bl + 1] * fr
		lines += "  %s: u=%.2f 枝中心线 y=%.0f  图中心 y=%.0f  偏离 %+.0f\n" % [id2, u, cy, c2.y, c2.y - cy]
	var f2 := FileAccess.open("res://tools/ref/plan_moved_table.txt", FileAccess.WRITE)
	f2.store_string(lines)
	f2.close()
	print("T2_OK")
	quit()
