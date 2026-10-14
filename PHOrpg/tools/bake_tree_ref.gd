class_name BakeTreeRef
extends RefCounted

## 参考渲染：把整棵树按远景格（UNIT 树格/格）采样成一张位图。
## 用途只有一个：判断「只画结构」「只画叶」时，图上还读不读得出是一棵树。
## 不是游戏资产 —— 游戏里远景是逐格字符，这里按墨量画方块（形状判断更直接）。
const UNIT := 23.3
const CW := 8
const CH := 12
const DEFAULT_COLS := 240
const DEFAULT_ROWS := 88

static var _inkmap: Dictionary = {}

## 参考渲染用墨量：直接从调色板的实测表取（"要观感就预烘"），不猜。
static func ink(c: String) -> float:
	if c == "" or c == " ":
		return 0.0
	if _inkmap.is_empty():
		for tbl in [ArtPalette.FILL, ArtPalette.LEAF, ArtPalette.BARK]:
			for e in tbl:
				_inkmap[String(e[0])] = float(e[1])
		_inkmap["╱"] = 0.056
		_inkmap["╲"] = 0.056
		_inkmap["│"] = 0.039
	return float(_inkmap.get(c, 0.5))

## part: TreeSource.Part.*；返回 {path, cells, ink_ratio, msec}
static func bake(part: int, path: String, cols := DEFAULT_COLS, rows := DEFAULT_ROWS) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	TreeSource.part = part
	TreeSource._ensure()
	var img := Image.create(cols * CW, rows * CH, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.06, 0.05, 1.0))
	var on := 0
	var total := 0
	var half := UNIT * 0.5
	for r in range(rows):
		for c in range(cols):
			total += 1
			var ch := TreeSource.char_at(float(c) * UNIT + half, float(r) * UNIT + half)
			var k := ink(ch)
			if k <= 0.0:
				continue
			on += 1
			var col := Color(0.28 + 0.60 * k, 0.52 + 0.42 * k, 0.24 + 0.20 * k, 1.0)
			img.fill_rect(Rect2i(c * CW, r * CH, CW, CH), col)
	var err := img.save_png(path)
	var msec := Time.get_ticks_msec() - t0
	return {"path": path, "cells": total, "ink_ratio": float(on) / float(total), "msec": msec, "err": err}

## 只跑一遍叶子逻辑的性能探针：远景一行（cols 格）要多少微秒
static func leaf_probe(cols := DEFAULT_COLS) -> Dictionary:
	TreeSource.part = TreeSource.Part.LEAVES
	TreeSource._ensure()
	var t0 := Time.get_ticks_usec()
	var hit := 0
	for c in range(cols):
		if TreeSource.char_at(float(c) * UNIT + UNIT * 0.5, 900.0) != " ":
			hit += 1
	var us := Time.get_ticks_usec() - t0
	return {"cols": cols, "usec": us, "usec_per_cell": float(us) / float(cols), "hit": hit, "clumps": TreeSource._leaf_n}

## 3x5 数字点阵：让施工图自己带编号（图上画中文不行，数字行）
const DIGITS := ["111101101101111", "010110010010111", "111001111100111", "111001111001111",
	"101101111001001", "111100111001111", "111100111101111", "111001001001001",
	"111101111101111", "111101111001111"]

static func _digit(img: Image, x: int, y: int, d: int, col: Color, sc: int) -> void:
	var pat: String = DIGITS[clampi(d, 0, 9)]
	for r in range(5):
		for c in range(3):
			if pat[r * 3 + c] == "1":
				img.fill_rect(Rect2i(x + c * sc, y + r * sc, sc, sc), col)

static func _frame(img: Image, r: Rect2, col: Color, w: int) -> void:
	var x0 := maxi(0, int(r.position.x))
	var y0 := maxi(0, int(r.position.y))
	var x1 := mini(img.get_width() - 1, int(r.position.x + r.size.x))
	var y1 := mini(img.get_height() - 1, int(r.position.y + r.size.y))
	img.fill_rect(Rect2i(x0, y0, x1 - x0 + 1, w), col)
	img.fill_rect(Rect2i(x0, y1 - w + 1, x1 - x0 + 1, w), col)
	img.fill_rect(Rect2i(x0, y0, w, y1 - y0 + 1), col)
	img.fill_rect(Rect2i(x1 - w + 1, y0, w, y1 - y0 + 1), col)

## 施工图：整棵树 + 每张图的截取区（外框 = 贴图区，内框 = 工程区，编号 = PLAN_ORDER 序号）
static func bake_plan(path: String, leaf_layer := false, px := 0.5) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	TreeSource.part = TreeSource.Part.LEAVES if leaf_layer else TreeSource.Part.STRUCTURE
	TreeSource._ensure()
	var iw := int(float(TreeSource.W) * px)
	var ih := int(float(TreeSource.H) * px)
	var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.06, 0.06, 1.0))
	var step := 1.0 / px
	var block := maxi(1, int(round(px)))
	var y := step * 0.5
	while y < float(TreeSource.H):
		var x := step * 0.5
		while x < float(TreeSource.W):
			var k := ink(TreeSource.char_at(x, y))
			if k > 0.0:
				img.fill_rect(Rect2i(int(x * px), int(y * px), block, block),
					Color(0.26 + 0.34 * k, 0.36 + 0.34 * k, 0.32 + 0.28 * k, 1.0))
			x += step
		y += step
	for L in _links():
		var ca: Vector2 = TreeSource.MAP_CENTER.get(String(L["a"]), Vector2.ZERO)
		var cb: Vector2 = TreeSource.MAP_CENTER.get(String(L["b"]), Vector2.ZERO)
		var lc := Color(0.60, 0.92, 0.62) if String(L["t"]) == "main" else Color(1.0, 0.70, 0.30)
		_seg(img, ca, cb, lc, px, 2)
	var plan := TreeSource.plan()
	for e in plan:
		var kind: String = e["kind"]
		var base := 0.55
		if kind == "树干段":
			base = 0.09
		elif kind == "树枝段":
			base = 0.85
		elif kind == "侧枝房间":
			base = 0.0
		var n := int(e["n"])
		var col := Color.from_hsv(fposmod(base + 0.013 * float(n), 1.0), 0.92, 1.0)
		var spr: Rect2 = e["sprite"]
		var eng: Rect2 = e["eng"]
		_frame(img, Rect2(spr.position * px, spr.size * px), col.darkened(0.5), 1)
		_frame(img, Rect2(eng.position * px, eng.size * px), col, 1)
		var lx := clampi(int(spr.position.x * px) + 3, 0, iw - 14)
		var ly := clampi(int(spr.position.y * px) + 3, 0, ih - 12)
		_digit(img, lx, ly, n / 10, col, 2)
		_digit(img, lx + 7, ly, n % 10, col, 2)
	var err := img.save_png(path)
	return {"path": path, "w": iw, "h": ih, "msec": Time.get_ticks_msec() - t0, "err": err, "maps": plan.size()}

## 把新方案直接画在**用户标注图**上：能一眼看出箭头尖端和框是否对上了。
static func bake_plan_over(path: String, base_path: String) -> Dictionary:
	var img := Image.load_from_file(base_path)
	if img == null:
		return {"err": 1}
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var iw := img.get_width()
	var ih := img.get_height()
	var sx := float(iw) / float(TreeSource.W)
	var syf := float(ih) / float(TreeSource.H)
	var plan := TreeSource.plan()
	for e in plan:
		var kind: String = e["kind"]
		var base := 0.55
		if kind == "树干段":
			base = 0.09
		elif kind == "树枝段":
			base = 0.85
		elif kind == "侧枝房间":
			base = 0.0
		var n := int(e["n"])
		var col := Color.from_hsv(fposmod(base + 0.013 * float(n), 1.0), 0.95, 1.0)
		var spr: Rect2 = e["sprite"]
		var eng: Rect2 = e["eng"]
		_frame(img, Rect2(spr.position.x * sx, spr.position.y * syf, spr.size.x * sx, spr.size.y * syf), col, 2)
		_frame(img, Rect2(eng.position.x * sx, eng.position.y * syf, eng.size.x * sx, eng.size.y * syf), col.darkened(0.25), 1)
		var c: Vector2 = TreeSource.MAP_CENTER[e["id"]]
		var cx := c.x * sx
		var cy := c.y * syf
		img.fill_rect(Rect2i(int(cx) - 4, int(cy), 9, 1), Color(1, 1, 1))
		img.fill_rect(Rect2i(int(cx), int(cy) - 4, 1, 9), Color(1, 1, 1))
		var lx := clampi(int(spr.position.x * sx) + 3, 0, iw - 14)
		var ly := clampi(int(spr.position.y * syf) + 12, 0, ih - 12)
		_digit(img, lx, ly, n / 10, col, 2)
		_digit(img, lx + 7, ly, n % 10, col, 2)
	var err := img.save_png(path)
	return {"path": path, "maps": plan.size(), "err": err}

## 传送门连接线（数据来自场景里真实的 portal target_map，见 tools/ref/portal_links.json）
static func _links() -> Array:
	var f := FileAccess.open("res://tools/ref/portal_links.json", FileAccess.READ)
	if f == null:
		return []
	var v = JSON.parse_string(f.get_as_text())
	return v if v is Array else []

static func _seg(img: Image, a: Vector2, b: Vector2, col: Color, px: float, w: int) -> void:
	var pa := a * px
	var pb := b * px
	var n := int(maxf(absf(pb.x - pa.x), absf(pb.y - pa.y))) + 1
	for i in range(n + 1):
		var t := float(i) / float(n)
		var p := pa.lerp(pb, t)
		img.fill_rect(Rect2i(int(p.x) - w / 2, int(p.y) - w / 2, w, w), col)

## 任意区域参考渲染（看纹理用）。leaf_layer=false = 结构（会画树皮长条）。
static func bake_region(path: String, leaf_layer: bool, px: float, reg: Rect2) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	TreeSource.part = TreeSource.Part.LEAVES if leaf_layer else TreeSource.Part.STRUCTURE
	TreeSource._ensure()
	var iw := maxi(1, int(reg.size.x * px))
	var ih := maxi(1, int(reg.size.y * px))
	var img := Image.create(iw, ih, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.06, 0.06, 1.0))
	var step := 1.0 / px
	var block := maxi(1, int(round(px)))
	var y := reg.position.y + step * 0.5
	while y < reg.position.y + reg.size.y:
		var x := reg.position.x + step * 0.5
		while x < reg.position.x + reg.size.x:
			var k := ink(TreeSource.char_at(x, y))
			if k > 0.0:
				img.fill_rect(Rect2i(int((x - reg.position.x) * px), int((y - reg.position.y) * px), block, block),
					Color(0.26 + 0.34 * k, 0.36 + 0.34 * k, 0.32 + 0.28 * k, 1.0))
			x += step
		y += step
	var err := img.save_png(path)
	return {"path": path, "w": iw, "h": ih, "msec": Time.get_ticks_msec() - t0, "err": err}
