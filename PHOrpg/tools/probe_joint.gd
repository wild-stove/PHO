extends SceneTree

## 面覆盖率（不是一条线）：在树干/大枝的实心区里统计纹理格占比，以及
## "两条纹理之间的填充整块"有多长。
func _initialize() -> void:
	TreeSource._ensure()
	var bark := 0
	var fill := 0
	var runs := {}
	for y in range(1300, 1990, 2):
		var run := 0
		for x in range(2660, 2941, 2):
			var fx := float(x)
			var fy := float(y)
			var ch := TreeSource.char_at(fx, fy)
			if ch == " ":
				if run > 0:
					runs[run] = int(runs.get(run, 0)) + 1
					run = 0
				continue
			var isb := ch != ArtPalette.fill_for(TreeSource._struct_ink(fx, fy), fx, fy)
			if isb:
				bark += 1
				if run > 0:
					runs[run] = int(runs.get(run, 0)) + 1
					run = 0
			else:
				fill += 1
				run += 1
	var out := "树干面积统计：纹理 %d / 填充 %d = %.1f%%\n" % [bark, fill, 100.0 * float(bark) / float(maxi(1, bark + fill))]
	var ks := runs.keys()
	ks.sort()
	var top := ""
	for i in range(maxi(0, ks.size() - 10), ks.size()):
		top += "%d格×%d条 " % [ks[i], runs[ks[i]]]
	out += "两条纹理之间的填充段（按长度）：… " + top + "\n"
	var f := FileAccess.open("res://tools/ref/probe_bark.txt", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("AREA_OK")
	quit()
