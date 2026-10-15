extends SceneTree

## 焊缝密度：沿大枝的**真实中心线**走，只在"确实处于焊缝"的格子上统计字符密度。
## （直接用 s=0 的 cy 当直线会在陡枝上跑偏，量到的是焊缝以外的区域。）
func _initialize() -> void:
	TreeSource._ensure()
	var stride := TreeSource.NSAMP + 1
	var out := ""
	var tot := 0
	var tot_hit := 0
	var maxrun := 0
	for i in range(TreeSource._nb):
		var dir := float(TreeSource._b_dir[i])
		var ln := float(TreeSource._b_len[i])
		var n := 0
		var hit := 0
		var run := 0
		var mx := 0
		var st := 0.0
		while st <= ln * 0.4:
			var u := st / ln
			var f := u * float(TreeSource.NSAMP)
			var k := clampi(int(f), 0, TreeSource.NSAMP - 1)
			var fr := f - float(k)
			var bl := i * stride + k
			var cy := TreeSource._b_cy[bl] * (1.0 - fr) + TreeSource._b_cy[bl + 1] * fr
			var px := float(TreeSource.TRUNK_X) + dir * st
			var ft := TreeSource._feature_at(px, cy)
			var ink := float(ft.get("ink", 0.0))
			var sec := float(ft.get("sec", 0.0))
			if ink - sec < ArtPalette.BARK_WELD:
				n += 1
				var ch := TreeSource.char_at(px, cy)
				var isb := ch != " " and ch != ArtPalette.fill_for(TreeSource._struct_ink(px, cy), px, cy)
				if isb:
					hit += 1
					run += 1
					mx = maxi(mx, run)
				else:
					run = 0
			st += 1.0
		tot += n
		tot_hit += hit
		maxrun = maxi(maxrun, mx)
		out += "枝%d 焊缝格 %d，其中有字符 %d（%d%%），最长连续 %d\n" % [i, n, hit, int(100.0 * hit / float(maxi(1, n))), mx]
	out += "合计：焊缝 %d 格，有字符 %d 格 = %.0f%%，最长连续 %d\n" % [tot, tot_hit, 100.0 * tot_hit / float(maxi(1, tot)), maxrun]
	var f := FileAccess.open("res://tools/ref/probe_weld.txt", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("WELD2_OK")
	quit()
