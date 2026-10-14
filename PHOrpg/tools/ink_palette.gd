extends SceneTree

## 用字墨量表：把项目**真正会画**的字符逐个量出墨量，按密度排序。
## 词汇表**不抄**——直接从 tests/test_font.gd 的 ART_VOCAB 常量取（那份是防豆腐块的唯一真源）。
## 结论用法：亮度 = 用字。想更亮就多用高墨量字符当填充，别去换字体（换字体=缺字）。
var ts: TextServer = null

func _initialize() -> void:
	ts = TextServerManager.get_primary_interface()
	var S = load("res://tests/test_font.gd")
	var cmap: Dictionary = S.get_script_constant_map()
	var vocab: String = String(cmap.get("ART_VOCAB", ""))
	var bytes := FileAccess.get_file_as_bytes("res://fonts/NotoSansSC-VF.ttf")
	var rid := ts.create_font()
	ts.font_set_data(rid, bytes)
	ts.font_set_antialiasing(rid, TextServer.FONT_ANTIALIASING_GRAY)
	ts.font_set_subpixel_positioning(rid, TextServer.SUBPIXEL_POSITIONING_DISABLED)
	var rows := []
	for i in range(vocab.length()):
		var ch := vocab[i]
		rows.append({"ch": ch, "i16": _ink(rid, 16, ch), "i10": _ink(rid, 10, ch)})
	rows.sort_custom(func(a, b): return a["i16"] > b["i16"])
	var out := "ART_VOCAB 长度=%d  字体=Noto Sans SC(默认实例)  ink=墨量/字号^2\n" % vocab.length()
	out += "序号 字符   ink@16  ink@10\n"
	for i in range(rows.size()):
		out += "%3d  %s   %.4f  %.4f\n" % [i + 1, rows[i]["ch"], rows[i]["i16"], rows[i]["i10"]]
	# 分档：能当填充的 / 只能当线或细节的
	var fill := 0
	var mid := 0
	var thin := 0
	for r in rows:
		if r["i16"] >= 0.15:
			fill += 1
		elif r["i16"] >= 0.06:
			mid += 1
		else:
			thin += 1
	out += "分档（@16）：填充>=0.15 -> %d 个 ；中等 0.06~0.15 -> %d 个 ；细线<0.06 -> %d 个\n" % [fill, mid, thin]
	var f := FileAccess.open("res://tools/ref/ink_palette.txt", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("PALETTE_OK rows=", rows.size())
	quit()

func _ink(rid: RID, size: int, ch: String) -> float:
	var vi := Vector2i(size, 0)
	var idx := ts.font_get_glyph_index(rid, size, ch.unicode_at(0), 0)
	if idx == 0:
		return -1.0
	ts.font_render_glyph(rid, vi, idx)
	var ti := ts.font_get_glyph_texture_idx(rid, vi, idx)
	var img := ts.font_get_texture_image(rid, vi, ti)
	if img == null:
		return -1.0
	var uv := ts.font_get_glyph_uv_rect(rid, vi, idx)
	var ink := 0.0
	for y in range(int(uv.position.y), int(uv.position.y + uv.size.y)):
		for x in range(int(uv.position.x), int(uv.position.x + uv.size.x)):
			ink += float(img.get_pixel(x, y).a)
	return ink / float(size * size)
