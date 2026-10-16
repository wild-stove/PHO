class_name NearOverlay
extends RefCounted
## 近景叠加层：把 ⟨近景编辑器.html⟩ 的改动（样式块 + 单格）叠到树窗口字符上。
##
## 数据（编辑器写、游戏读，**两边必须逐格一致**）：
##   res://data/near/<map_key>.json  {"<map_id>": {"ops":[{style,x,y,w,h}], "cells":[[x,y,ch],…]}}
##   res://data/near/styles.json     {"<style_id>": {"name":…, "cells":["██","██",…]}}
##
## 一个 op = {style, x, y, w, h, ax, ay}：
##   (x,y,w,h) 是**被铺的矩形**； (ax,ay) 是**平铺原点** = 框选时按下的那个角。
## 平铺规则（用户定稿）：**从按下的那个角开始平铺** —— 所以第 (x,y) 格取
## style[posmod(y-ay, h)][posmod(x-ax, w)]。矩形可以往任意方向长，相位始终跟着按下角。
## 先铺全部 ops（按记录顺序），再写 cells（画笔），与编辑器渲染顺序一致。

var ops: Array = []
var cells: Array = []
var styles: Dictionary = {}

static var _cache: Dictionary = {}
static var _styles_cache: Dictionary = {}
static var _styles_loaded := false

## Godot 4 的 "".split("") 不按字符切（会留下整串），必须自己切。
static func chars_of(s: String) -> Array:
	var a: Array = []
	for i in s.length():
		a.append(s[i])
	return a

static func dir() -> String:
	return "res://data/near/"

## 文件名用地图键（去掉 lv0_ 前缀），与工具里的导出命名一致。
static func map_key(map_id: String) -> String:
	return String(map_id).replace("lv0_", "")

static func load_styles() -> Dictionary:
	if not _styles_loaded:
		_styles_loaded = true
		_styles_cache = _read_json(dir() + "styles.json")
	return _styles_cache

static func for_map(map_id: String) -> NearOverlay:
	var key := String(map_id)
	if _cache.has(key):
		return _cache[key]
	var ov := NearOverlay.new()
	ov.styles = load_styles()
	var d := _read_json(dir() + map_key(key) + ".json")
	var body: Dictionary = {}
	if d.has(key):
		body = d[key]
	elif d.has("ops") or d.has("cells"):
		body = d
	ov.ops = body.get("ops", [])
	ov.cells = body.get("cells", [])
	_cache[key] = ov
	return ov

static func clear_cache() -> void:
	_cache.clear()
	_styles_cache = {}
	_styles_loaded = false

static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return v if v is Dictionary else {}

func is_empty() -> bool:
	return ops.is_empty() and cells.is_empty()

func style_size(id: String) -> Vector2i:
	var st: Dictionary = styles.get(id, {})
	var scells: Array = st.get("cells", [])
	var sw := 0
	for r in scells:
		sw = maxi(sw, String(r).length())
	return Vector2i(sw, scells.size())

## 叠到一组行上（原地修改 lines 的元素）。lines 为 Array（元素是 String）。
func apply(lines: Array) -> void:
	if is_empty() or lines.is_empty():
		return
	var rows: Array = []
	for l in lines:
		rows.append(chars_of(String(l)))
	for op in ops:
		var id := String(op.get("style", ""))
		var sz := style_size(id)
		if sz.x <= 0 or sz.y <= 0:
			continue
		var scells: Array = (styles.get(id, {}) as Dictionary).get("cells", [])
		var rx := int(op.get("x", 0))
		var ry := int(op.get("y", 0))
		var rw := int(op.get("w", 0))
		var rh := int(op.get("h", 0))
		var ax := int(op.get("ax", rx))     # 老数据没有 ax/ay 时退回矩形左上角
		var ay := int(op.get("ay", ry))
		for y in range(ry, ry + rh):
			if y < 0 or y >= rows.size():
				continue
			var row: Array = rows[y]
			for x in range(rx, rx + rw):
				if x < 0 or x >= row.size():
					continue
				var sx := posmod(x - ax, sz.x)
				var src := String(scells[posmod(y - ay, sz.y)])
				row[x] = src.substr(sx, 1) if sx < src.length() else " "
	for c in cells:
		if not (c is Array) or c.size() < 3:
			continue
		var x := int(c[0])
		var y := int(c[1])
		if y < 0 or y >= rows.size():
			continue
		var row: Array = rows[y]
		if x < 0 or x >= row.size():
			continue
		row[x] = String(c[2])
	var out: Array = []
	for row in rows:
		out.append("".join(row))
	for i in range(lines.size()):
		lines[i] = out[i]
