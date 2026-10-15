extends SceneTree

## 焊缝宽度 vs 阈值：沿各枝真实中心线统计"落在焊缝里"的格数。
## 宽度与阈值不是线性关系（还含 0.07 的几何偏移），必须量。
func _initialize() -> void:
	TreeSource._ensure()
	var stride := TreeSource.NSAMP + 1
	var ws := [0.12, 0.10, 0.08, 0.06, 0.05, 0.04, 0.03, 0.02]
	var tot := {}
	for w in ws:
		tot[w] = 0
	for i in range(TreeSource._nb):
		var dir := float(TreeSource._b_dir[i])
		var ln := float(TreeSource._b_len[i])
		var st := 0.0
		while st <= ln * 0.6:
			var u := st / ln
			var f := u * float(TreeSource.NSAMP)
			var k := clampi(int(f), 0, TreeSource.NSAMP - 1)
			var fr := f - float(k)
			var bl := i * stride + k
			var cy := TreeSource._b_cy[bl] * (1.0 - fr) + TreeSource._b_cy[bl + 1] * fr
			var px := float(TreeSource.TRUNK_X) + dir * st
			var ft := TreeSource._feature_at(px, cy)
			var d := float(ft.get("ink", 0.0)) - float(ft.get("sec", 0.0))
			for w in ws:
				if d < float(w):
					tot[w] = int(tot[w]) + 1
			st += 1.0
	var out := "沿中心线 0~0.6 枝长：\n"
	for w in ws:
		out += "  阈值 %.2f -> 焊缝 %d 格\n" % [float(w), int(tot[w])]
	var base := float(tot[0.12])
	out += "相对阈值 0.12："
	for w in ws:
		out += "%.2f:%.2f  " % [float(w), float(tot[w]) / maxf(1.0, base)]
	var f := FileAccess.open("res://tools/ref/probe_weld_width.txt", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("WIDTH_OK")
	quit()
