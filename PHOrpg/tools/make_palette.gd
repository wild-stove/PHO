extends SceneTree

## 调色板测量：把 ArtPalette 里**实际用到的**字符逐个量出来（现测，不用估算），
## 按墨量排序输出成可以贴回 art_palette.gd 的行。
func _initialize() -> void:
	var sets := {"FILL": ArtPalette.FILL, "LEAF": ArtPalette.LEAF, "BARK": ArtPalette.BARK}
	var out := ""
	for name in sets.keys():
		var rows := []
		for e in sets[name]:
			var ch := String(e[0])
			rows.append({"ch": ch, "ink": ArtPalette.ink(ch, 16)})
		rows.sort_custom(func(a, b): return a["ink"] > b["ink"])
		out += "== %s ==\n" % name
		var line := "const %s := [\n" % name
		var buf := ""
		for r in rows:
			buf += "\t[\"%s\", %.3f], " % [r["ch"], r["ink"]]
		out += line + buf + "\n]\n"
		for r in rows:
			out += "  %s %.4f\n" % [r["ch"], r["ink"]]
	var f := FileAccess.open("res://tools/ref/palette_measured.txt", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("MEASURE_OK")
	quit()
