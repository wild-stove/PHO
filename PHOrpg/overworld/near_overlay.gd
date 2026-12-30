class_name NearOverlay
extends RefCounted
## 近景叠加层：把 ⟨近景编辑器.html⟩ 的改动（样式块 + 单格）叠到树窗口字符上。
##
## 数据（编辑器写、游戏读，**两边必须逐格一致**）：
##   res://data/near/<map_key>.json  {"<map_id>": {"ops":[{style,x,y,w,h}], "cells":[[x,y,ch],…]}}
##   res://data/near/styles.json     {"<style_id>": {"name":…, "cells":["██","██",…]}}
##
## 一个 op = {style, x, y, w, h}（可带 color）。
## 平铺规则（用户定稿，已废弃"相位"）：**一律从矩形左上角 (x, y) 开始铺** ——
## 第 (x,y) 格取 style[posmod(y - y0, h)][posmod(x - x0, w)]。
## 历史：曾经支持"从框选按下的那个角起铺"，实测多出一堆相位 bug（同一样式在两处看起来不同），
## 已彻底去掉：数据里不再有 ax/ay，算法也不再读它。
## 先铺全部 ops（按记录顺序），再写 cells（画笔），与编辑器渲染顺序一致。
##
## **分色**：每个 op / cell 可以带 "color"（"#rrggbb"）。apply() 除了原地改 lines，
## 还会**返回改动过的格子列表** [[col,row,ch,Color], …] —— 基础层仍由 GlyphGrid 画（单色），
## 这些格子由 Scenery 用各自颜色重画一遍，于是"你加的内容"在游戏里就能和原树区分开。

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
	# 地图文件自带的样式（_styles）：自建样式随图走，漏了 styles.json 也不会失效
	var inline_styles: Dictionary = body.get("_styles", {})
	if not inline_styles.is_empty():
		var merged: Dictionary = ov.styles.duplicate()
		for k in inline_styles.keys():
			merged[k] = inline_styles[k]
		ov.styles = merged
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

## 引用了但找不到定义的样式 id —— 这些 op 会被跳过（**必须报出来**，不能静默不画）
func missing_styles() -> Array:
	var out: Array = []
	for op in ops:
		var id := String(op.get("style", ""))
		if not styles.has(id) and not out.has(id):
			out.append(id)
	return out

func style_size(id: String) -> Vector2i:
	var st: Dictionary = styles.get(id, {})
	var scells: Array = st.get("cells", [])
	var sw := 0
	for r in scells:
		sw = maxi(sw, String(r).length())
	return Vector2i(sw, scells.size())

## 叠到一组行上（原地修改 lines 的元素）。lines 为 Array（元素是 String）。
## 默认色：编辑器没给 color 时**按样式种类**取色 —— 必须与 ⟨近景编辑器.html⟩ 的 KIND_COLOR 一致，
## 否则老数据（地图文件里没写 color）在编辑器里是青/紫、进游戏却全变琥珀。
const DEFAULT_COLOR := "#ffd479"
const KIND_COLOR := {"platform": "#ffd479", "object": "#8fe3ff", "texture": "#c8b6ff", "other": "#ff9ec4"}

## **颜色表**：res://data/near/colors.json 是唯一真源，形如
##   { "platform": "#ffd479", "object": "#8fe3ff", "texture": "#c8b6ff", "brush": "#ff9ec4", "tint": true }
## 改完在控制台敲一次 colors 命令即生效（不必重启）。tint=false 就是「新增内容与树同色」。
const COLORS_PATH := "res://data/near/colors.json"
static var kind_colors: Dictionary = {}
static var colors_loaded := false

## 分色开关（调试核对用）：控制台 tint off 就是「干净」的样子。
static var tint_enabled := true

static func load_colors(force := false) -> Dictionary:
	if colors_loaded and not force:
		return kind_colors
	colors_loaded = true
	kind_colors = KIND_COLOR.duplicate()
	var d := _read_json(COLORS_PATH)
	for k in d.keys():
		var key := String(k)
		if key == "tint":
			tint_enabled = bool(d[k])
		elif key == "brush":
			kind_colors["other"] = String(d[k])
		else:
			kind_colors[key] = String(d[k])
	return kind_colors

## 重新读颜色表（控制台 colors 命令用）
static func reload_colors() -> Dictionary:
	var c := load_colors(true)
	_cache.clear()
	return c

static func kind_color(kind: String) -> Color:
	var m := load_colors()
	return Color(String(m.get(kind, m.get("other", DEFAULT_COLOR))))

static func parse_color(hex: String) -> Color:
	return Color(hex) if hex.is_valid_html_color() else Color(DEFAULT_COLOR)

## 一个 op 的颜色：显式 color 优先，其次 colors.json 按 style_id 指定色，最后按样式种类
func color_for(op: Dictionary) -> Color:
	var explicit := String(op.get("color", ""))
	if explicit != "" and explicit.is_valid_html_color():
		return Color(explicit)
	var sid := String(op.get("style", ""))
	var m := load_colors()
	if sid != "" and m.has(sid):
		return Color(String(m[sid]))
	var st: Dictionary = styles.get(sid, {})
	return kind_color(String(st.get("kind", "other")))

## 改 lines 并返回需要**重画上色**的格子（同坐标仅保留最上层字符，绝不重叠双渲染）
func apply(lines: Array) -> Array:
	var colored: Array = []
	if is_empty() or lines.is_empty():
		return colored
	var rows: Array = []
	for l in lines:
		rows.append(chars_of(String(l)))
	var top_map: Dictionary = {} # Vector2i(x, y) -> [x, y, ch, Color]
	for op in ops:
		var id := String(op.get("style", ""))
		var sz := style_size(id)
		if sz.x <= 0 or sz.y <= 0:
			continue
		var scells: Array = (styles.get(id, {}) as Dictionary).get("cells", [])
		var op_color := color_for(op)
		var rx := int(op.get("x", 0))
		var ry := int(op.get("y", 0))
		var rw := int(op.get("w", 0))
		var rh := int(op.get("h", 0))
		# 平铺一律从矩形左上角开始（相位功能已移除）
		for y in range(ry, ry + rh):
			if y < 0 or y >= rows.size():
				continue
			var row: Array = rows[y]
			for x in range(rx, rx + rw):
				if x < 0 or x >= row.size():
					continue
				var sx := posmod(x - rx, sz.x)
				var src := String(scells[posmod(y - ry, sz.y)])
				var ch := src.substr(sx, 1) if sx < src.length() else " "
				row[x] = ch
				var key := Vector2i(x, y)
				if ch == " ":
					top_map.erase(key)
				else:
					top_map[key] = [x, y, ch, op_color]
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
		var ch := String(c[2])
		row[x] = ch
		var key := Vector2i(x, y)
		if ch == " ":
			top_map.erase(key)
		else:
			top_map[key] = [x, y, ch, parse_color(String(c[3]) if c.size() > 3 else String(load_colors().get("other", DEFAULT_COLOR)))]
	var out: Array = []
	for row in rows:
		out.append("".join(row))
	for i in range(lines.size()):
		lines[i] = out[i]
	for v in top_map.values():
		colored.append(v)
	return colored
