extends SceneTree

## 最终口径（与 tests/test_junction.gd 完全一致），在**干净进程**里跑，作为权威数字。
func _initialize() -> void:
	TreeSource._ensure()
	var stride := TreeSource.NSAMP + 1
	var with_weld := 0
	var with_bark := 0
	var out := ""
	for i in range(TreeSource._nb):
		var dir := float(TreeSource._b_dir[i])
		var ln := float(TreeSource._b_len[i])
		var first := -1.0
		var bark := 0
		var st := 0.0
		while st <= ln * 0.4:
			var u := st / ln
			var f := u * float(TreeSource.NSAMP)
			var k := clampi(int(f), 0, TreeSource.NSAMP - 1)
			var fr := f - float(k)
			var bl := i * stride + k
			var cy := TreeSource._b_cy[bl] * (1.0 - fr) + TreeSource._b_cy[bl + 1] * fr
			var px := float(TreeSource.TRUNK_X) + dir * st
			var ch := TreeSource.char_at(px, cy)
			if ch != ArtPalette.fill_for(TreeSource._struct_ink(px, cy), px, cy):
				bark += 1
				if first < 0.0:
					first = st
			st += 2.0
		if first >= 6.0:
			with_weld += 1
		if bark >= 20:
			with_bark += 1
		out += "枝%d 首条树皮 s=%.0f 中心线条数=%d\n" % [i, first, bark]
	out += "有焊缝(首条>=6)的枝: %d/7   有树皮(>=20)的枝: %d/7\n" % [with_weld, with_bark]
	var f2 := FileAccess.open("res://tools/ref/probe_joint.txt", FileAccess.WRITE)
	f2.store_string(out)
	f2.close()
	print("PROBE6_OK with_weld=", with_weld, " with_bark=", with_bark)
	quit()
