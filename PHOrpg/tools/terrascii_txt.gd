class_name TerraTxt
extends RefCounted
## TERRASCII 纯文本导出的解析器。
##
## 格式**不是猜的** —— 是从 TERRASCII 源码里读出来的
## （PHOrpg/tools/terrascii/index.html 的 buildSelectedMapTextExport / mapToTextLayer /
## symbolSummaryLines）。选中所属地图的 .txt 长这样：
##
##     TERRASCII SELECTED MAP EXPORT
##     Project: <项目名>
##     Exported: <ISO 时间>
##     Map: [<col>,<row>]
##     Layer: <图层名>
##     Tile size: <W>x<H> cells
##     （空行）
##     === Map [<col>,<row>] ===
##     <恰好 H 行，每行恰好 W 个字符>
##     （空行）
##     === Symbol Summary ===
##     [<图层名>]
##     <字符> = <显示名> | <颜色> | <分类>
##
## 工程级导出（Save Project → TXT）是同样的小节**按图层分组重复**，
## 每段前面多一行 "### Layer: <名> ###"。
##
## ⚠️ **空格是有意义的地图内容**（空地形），所以任何一步都不能 strip 地图行。

const MAP_HEAD := "=== Map ["
const SUMMARY_HEAD := "=== Symbol Summary ==="
const LAYER_GROUP := "### Layer: "

## 解析一段选中所属地图导出。
## 返回 {ok, error, project, map, layer, tile, grid, symbols}
static func parse(text: String) -> Dictionary:
	var out := {
		"ok": false, "error": "", "project": "", "map": Vector2i.ZERO,
		"layer": "", "tile": Vector2i.ZERO, "grid": PackedStringArray(), "symbols": [],
	}
	var lines := text.split("\n")
	# 去掉行尾的 \r（Windows 换行）
	for i in range(lines.size()):
		if lines[i].ends_with("\r"):
			lines[i] = lines[i].substr(0, lines[i].length() - 1)

	# ---- 头部 ----
	var map_line := -1
	var summary_line := -1
	for i in range(lines.size()):
		var t := lines[i]
		if t.begins_with("Project: "):
			out["project"] = t.substr(9)
		elif t.begins_with("Map: [") and map_line < 0:
			out["map"] = _parse_pair(t)
		elif t.begins_with("Layer: "):
			out["layer"] = t.substr(7)
		elif t.begins_with("Tile size: "):
			out["tile"] = _parse_tile(t)
		elif t.begins_with(MAP_HEAD):
			map_line = i
		elif t == SUMMARY_HEAD:
			summary_line = i
			break

	if map_line < 0:
		out["error"] = "找不到 '=== Map [...] ===' 小节"
		return out
	if out["tile"] == Vector2i.ZERO:
		out["error"] = "找不到 'Tile size: WxH cells'，无法知道地图尺寸"
		return out

	# ---- 地图网格：紧接小节之后的 H 行，原样保留（含尾部空格）----
	var w: int = out["tile"].x
	var h: int = out["tile"].y
	var grid := PackedStringArray()
	var i := map_line + 1
	while i < lines.size() and grid.size() < h:
		var t: String = lines[i]
		if t == SUMMARY_HEAD or t.begins_with(MAP_HEAD) or t.begins_with(LAYER_GROUP):
			break
		# 小节标题后的第一行之前可能有空行，跳过一次
		if t == "" and grid.size() == 0:
			i += 1
			continue
		grid.append(t)
		i += 1

	if grid.size() != h:
		out["error"] = "地图行数不对：期望 %d 行，实到 %d 行" % [h, grid.size()]
		return out
	for r in range(h):
		if grid[r].length() != w:
			out["error"] = "第 %d 行宽度不对：期望 %d，实际 %d" % [r, w, grid[r].length()]
			return out

	# ---- 符号汇总 ----
	if summary_line >= 0:
		var j := summary_line + 1
		while j < lines.size():
			var t: String = lines[j]
			if t.begins_with(LAYER_GROUP) or t == SUMMARY_HEAD:
				break
			var eq := t.find(" = ")
			if eq > 0:
				var rest := t.substr(eq + 3).split(" | ")
				out["symbols"].append({
					"char": t.substr(0, eq),
					"name": rest[0] if rest.size() > 0 else "",
					"color": rest[1] if rest.size() > 1 else "",
					"category": rest[2] if rest.size() > 2 else "",
				})
			j += 1

	out["grid"] = grid
	out["ok"] = true
	return out

static func _parse_pair(s: String) -> Vector2i:
	var a := s.find("[")
	var b := s.find("]")
	if a < 0 or b < 0:
		return Vector2i.ZERO
	var parts := s.substr(a + 1, b - a - 1).split(",")
	if parts.size() != 2:
		return Vector2i.ZERO
	return Vector2i(int(parts[0].strip_edges()), int(parts[1].strip_edges()))

## "Tile size: 24x18 cells" -> Vector2i(24, 18)
static func _parse_tile(s: String) -> Vector2i:
	var body := s.substr(11)
	body = body.replace("cells", "").strip_edges()
	var parts := body.split("x")
	if parts.size() != 2:
		return Vector2i.ZERO
	return Vector2i(int(parts[0]), int(parts[1]))

## 网格某格是不是实心。判定规则故意放在这里、而不是散在别处 ——
## 「哪些字符是地面」是**这一个决定**，改就该在一处改。
## 默认：空格和 '.' 是空的，其余都算实心。等 TERRASCII 里定好调色板再收窄。
static func is_solid(ch: String) -> bool:
	return ch != " " and ch != "." and ch != ""
