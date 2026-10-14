extends SceneTree

## 字重/加粗对墨量的影响：每种设置一个独立 RID，且**先测它自己**（避免共用字形缓存）。
var ts: TextServer = null
const PROBE := "█▓▒─║Ae#0α∂∫"

func _initialize() -> void:
	ts = TextServerManager.get_primary_interface()
	var bytes := FileAccess.get_file_as_bytes("res://fonts/NotoSansSC-VF.ttf")
	var out := ""
	var r0 := _mk(bytes, -1, 0.0)
	out += "supported_variation_list=" + JSON.stringify(ts.font_supported_variation_list(r0)) + "\n"
	out += "coords(default)=" + JSON.stringify(ts.font_get_variation_coordinates(r0)) + " embolden=" + str(ts.font_get_embolden(r0)) + "\n"
	out += "== 字重（独立 RID，各测自己） ==\n"
	for w in [300, 400, 500, 600, 700, 900]:
		var rid := _mk(bytes, w, 0.0)
		out += "  wght=%-4d ink16=%.4f ink10=%.4f\n" % [w, _avg(rid, 16), _avg(rid, 10)]
		ts.free_rid(rid)
	out += "== 加粗 embolden（默认字重） ==\n"
	for e in [0.0, 0.3, 0.6, 1.0, 1.5]:
		var rid2 := _mk(bytes, -1, e)
		out += "  embolden=%.1f ink16=%.4f ink10=%.4f\n" % [e, _avg(rid2, 16), _avg(rid2, 10)]
		ts.free_rid(rid2)
	out += "== 逐字 ink（字号16）：默认 / wght400 / embolden0.6 ==\n"
	var rA := _mk(bytes, -1, 0.0)
	var rB := _mk(bytes, 400, 0.0)
	var rC := _mk(bytes, -1, 0.6)
	for i in range(PROBE.length()):
		out += "  %s  %.4f %.4f %.4f\n" % [PROBE[i], _ink(rA, 16, PROBE[i]), _ink(rB, 16, PROBE[i]), _ink(rC, 16, PROBE[i])]
	var f := FileAccess.open("res://tools/ref/font_weight.txt", FileAccess.WRITE)
	f.store_string(out)
	f.close()
	print("WEIGHT_OK")
	quit()

func _mk(bytes: PackedByteArray, wght: int, emb: float) -> RID:
	var rid := ts.create_font()
	ts.font_set_data(rid, bytes)
	ts.font_set_antialiasing(rid, TextServer.FONT_ANTIALIASING_GRAY)
	ts.font_set_subpixel_positioning(rid, TextServer.SUBPIXEL_POSITIONING_DISABLED)
	if wght > 0:
		ts.font_set_variation_coordinates(rid, {"wght": float(wght)})
	if emb > 0.0:
		ts.font_set_embolden(rid, emb)
	return rid

func _avg(rid: RID, size: int) -> float:
	var s := 0.0
	for i in range(PROBE.length()):
		var v := _ink(rid, size, PROBE[i])
		if v > 0.0:
			s += v
	return s / float(PROBE.length())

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
