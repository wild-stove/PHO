extends SceneTree

## 字符亮度复测：**量真实栅格化墨量**（TextServer 低级 API，不需要显卡、不需要窗口）。
##   ink = 字形灰度墨量 / 字号² —— 同一字号下可直接比较字重/字体。
## 用 font_set_data 直接喂 TTF 字节（imported FontFile 的 get_rid() 是无效的，踩过）。
var ts: TextServer = null

const VOCAB := "AaBbEe#+*0o.,-" + "αβγδεθλμπρσφψω" + "∫∂Σ∮∇" + "≡≈≠≤≥√∞" \
	+ "█▓▒░▀▄▐" + "─│┌┐└┘├┤┬┴┼╔╗╚╝║═" + "╱╲" + "·•§¶†‡¤" + "中文"
const DENSITY := "█▓▒░▀▄▐╱╲─│═║┼"

func _initialize() -> void:
	ts = TextServerManager.get_primary_interface()
	var bytes := FileAccess.get_file_as_bytes("res://fonts/NotoSansSC-VF.ttf")
	print("ttf bytes=", bytes.size())
	var base_rid := ts.create_font()
	ts.font_set_data(base_rid, bytes)
	ts.font_set_antialiasing(base_rid, TextServer.FONT_ANTIALIASING_GRAY)
	ts.font_set_hinting(base_rid, TextServer.HINTING_NORMAL)
	ts.font_set_subpixel_positioning(base_rid, TextServer.SUBPIXEL_POSITIONING_DISABLED)
	ts.font_get_supported_chars(base_rid)     # 强制加载，再改变化
	var rids := [{"rid": base_rid, "w": 0}]
	for w in [400, 600, 700]:
		var vr := ts.create_font_linked_variation(base_rid)
		ts.font_set_variation_coordinates(vr, {"wght": float(w)})
		rids.append({"rid": vr, "w": w})
	var axes: Dictionary = ts.font_get_variation_coordinates(base_rid)
	var fnt := FileAccess.open("res://tools/ref/font_ink.txt", FileAccess.WRITE)
	fnt.store_string("variation coords(default)=" + JSON.stringify(axes) + "\n")
	for size in [16, 10]:
		print("== 字号 %d ==" % size)
		for c in rids:
			var r := _measure(c["rid"], size)
			print("  wght=%-4s ink=%.4f 支持 %d/%d 缺 %d" % [str(c["w"]) if c["w"] > 0 else "默认", r["ink"], r["ok"], VOCAB.length(), r["miss"]])
	fnt.store_string("== 单字 ink（字号16） 默认 / wght600 ==" + "\n")
	for i in range(DENSITY.length()):
		var ch := DENSITY[i]
		fnt.store_string("  %s  %.4f  %.4f\n" % [ch, _ink(rids[0]["rid"], 16, ch), _ink(rids[2]["rid"], 16, ch)])
	for i in range(VOCAB.length()):
		var ch2 := VOCAB[i]
		fnt.store_string("  %s  %.4f  %.4f\n" % [ch2, _ink(rids[0]["rid"], 16, ch2), _ink(rids[2]["rid"], 16, ch2)])
	fnt.close()
	for c in rids:
		ts.free_rid(c["rid"])
	quit()

func _measure(rid: RID, size: int) -> Dictionary:
	var sum := 0.0
	var ok := 0
	var miss := 0
	for i in range(VOCAB.length()):
		var v := _ink(rid, size, VOCAB[i])
		if v < 0.0:
			miss += 1
			continue
		sum += v
		ok += 1
	return {"ink": sum / maxf(1.0, float(ok)), "ok": ok, "miss": miss}

func _ink(rid: RID, size: int, ch: String) -> float:
	var vi := Vector2i(size, 0)
	var idx := ts.font_get_glyph_index(rid, size, ch.unicode_at(0), 0)
	if idx == 0:
		return -1.0
	ts.font_render_glyph(rid, vi, idx)
	var ti := ts.font_get_glyph_texture_idx(rid, vi, idx)
	if ti < 0:
		return -1.0
	var img := ts.font_get_texture_image(rid, vi, ti)
	if img == null:
		return -1.0
	var uv := ts.font_get_glyph_uv_rect(rid, vi, idx)
	if uv.size.x < 1.0 or uv.size.y < 1.0:
		return -1.0
	var ink := 0.0
	for y in range(int(uv.position.y), int(uv.position.y + uv.size.y)):
		for x in range(int(uv.position.x), int(uv.position.x + uv.size.x)):
			ink += float(img.get_pixel(x, y).a)
	return ink / float(size * size)
