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

## ---------------------------------------------------------------- 特定物体 = 字符块
##
## 按目前比例（一格 12x18 px、1280x720 屏幕约 107x40 格），**单个字符太小**，
## 一个「门」「存档点」「战斗触发」必须是一**块**字符，才能在画面上读得出来。
##
## 所以识别方式不是"找某个字符"，而是**找某个字符连成的矩形块**：
## 在 TERRASCII 里用同一个符号刷一小片，导入器把它收成一个物体。
## 块的位置和大小就是物体的位置和大小 —— 和地形用同一份数据，不会漂。

## **有意放置的物体必须是块，不是单格。** 一格 12x18 px，而屏幕约 107x40 格 ——
## 单格在画面上读不出来，玩家看不出"这里有个门"。
## 所以小于 min_w x min_h 的连通域一律不算物体（它只是地形）。
const OBJECT_MIN_W := 2
const OBJECT_MIN_H := 2

## 找出 grid 里某个字符连成的所有矩形块（4 连通），返回 [{rect: Rect2i, cells: int}]。
## 只返回**实心矩形**、且**不小于 OBJECT_MIN_W x OBJECT_MIN_H** 的连通域。
## 形状不满外接矩形、或太小的，一律当手绘地形，不是物体。
static func find_blocks(grid: PackedStringArray, ch: String, min_w: int = OBJECT_MIN_W, min_h: int = OBJECT_MIN_H) -> Array:
	var h := grid.size()
	if h == 0:
		return []
	var w: int = grid[0].length()
	var seen := []
	for r in range(h):
		var row := []
		for c in range(w):
			row.append(false)
		seen.append(row)
	var out: Array = []
	for r0 in range(h):
		for c0 in range(w):
			if seen[r0][c0] or grid[r0][c0] != ch:
				continue
			# 4 连通洪泛，顺便求外接盒
			var stack := [Vector2i(c0, r0)]
			seen[r0][c0] = true
			var min_c := c0
			var max_c := c0
			var min_r := r0
			var max_r := r0
			var cells := 0
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				cells += 1
				min_c = mini(min_c, p.x); max_c = maxi(max_c, p.x)
				min_r = mini(min_r, p.y); max_r = maxi(max_r, p.y)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = p + d
					if q.x < 0 or q.x >= w or q.y < 0 or q.y >= h:
						continue
					if seen[q.y][q.x] or grid[q.y][q.x] != ch:
						continue
					seen[q.y][q.x] = true
					stack.append(q)
			var bw := max_c - min_c + 1
			var bh := max_r - min_r + 1
			if cells != bw * bh:
				continue    # 不是实心矩形 -> 当成地形，不是物体
			if bw < min_w or bh < min_h:
				continue    # 太小 -> 单格读不出来，也只是地形
			out.append({"rect": Rect2i(min_c, min_r, bw, bh), "cells": cells})
	return out

## ---------------------------------------------------------------- 图层角色
##
## TERRASCII 的三层**名字可以改**，所以角色不能靠写死层名，要靠一份映射。
## 建议的对应关系（在 TERRASCII 里把层改名成左边这列）：
##
##   Terrain     -> 前景美术：**告诉玩家哪里能站**（不承担碰撞）
##   Structures  -> 碰撞：独立数据，取规整矩形块
##   Underground -> 物体：门 / 存档点 / 战斗触发（也是块）
##
## 之所以艺术层和碰撞层分开，是因为前景是 Brush Mix 拼的有机纹理，
## 逐格取碰撞会变成锯齿（走过去被一格小台阶卡住）。碰撞必须取矩形。
const ROLE_ART := "art"
const ROLE_COLLISION := "collision"
const ROLE_OBJECT := "object"

const LAYER_ROLES := {
	"Terrain": ROLE_ART,
	"Structures": ROLE_COLLISION,
	"Underground": ROLE_OBJECT,
}

## 层名 -> 角色。认不出来就返回空串（导入器应当**明确报错**，不要瞎猜）。
static func role_of(layer_name: String) -> String:
	return LAYER_ROLES.get(layer_name, "")

## 从碰撞层提取矩形块。
## **门槛是 1x1** —— 这是碰撞，不是物体：一格厚的墙完全合法，玩家撞它就行。
## （物体才需要最小块，因为单格在 107x40 的画面里读不出来。）
static func collision_rects(grid: PackedStringArray, ch: String) -> Array:
	return find_blocks(grid, ch, 1, 1)

## 网格某格是不是实心。判定规则故意放在这里、而不是散在别处 ——
## 「哪些字符是地面」是**这一个决定**，改就该在一处改。
## 默认：空格和 '.' 是空的，其余都算实心。等 TERRASCII 里定好调色板再收窄。
static func is_solid(ch: String) -> bool:
	return ch != " " and ch != "." and ch != ""
