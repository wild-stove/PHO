@tool
extends McpTestSuite
## TERRASCII 纯文本导出的解析器。
##
## 样例是**照源码里的生成逻辑手搓的**（PHOrpg/tools/terrascii/index.html 的
## buildSelectedMapTextExport / mapToTextLayer / symbolSummaryLines），
## 不是凭印象写的格式。

func suite_name() -> String:
	return "terrascii"

## 8 格宽 x 4 格高。第二行故意带**尾部空格** —— 那是地图内容（空地形），
## 任何一次 strip 都会把它吃掉，所以专门测。
func _sample() -> String:
	var rows := [
		"TERRASCII SELECTED MAP EXPORT",
		"Project: PHO",
		"Exported: 2026-01-01T00:00:00.000Z",
		"Map: [0,0]",
		"Layer: Terrain",
		"Tile size: 8x4 cells",
		"",
		"=== Map [0,0] ===",
		"........",
		"..~~    ",
		".~~~~~..",
		"........",
		"",
		"=== Symbol Summary ===",
		"[Terrain]",
		". = Grass | #4a7 | Land",
		"~ = Tree | #284 | Vegetation",
		"",
	]
	return "\n".join(rows)

func test_parses_header() -> void:
	var d := TerraTxt.parse(_sample())
	assert_true(d.ok, "应解析成功：" + str(d.error))
	assert_eq(d.project, "PHO", "项目名")
	assert_eq(d.layer, "Terrain", "图层名")
	assert_eq(d.map, Vector2i(0, 0), "地图坐标")
	assert_eq(d.tile, Vector2i(8, 4), "格子尺寸 WxH")

func test_grid_shape() -> void:
	var d := TerraTxt.parse(_sample())
	assert_true(d.ok, str(d.error))
	assert_eq(d.grid.size(), 4, "4 行")
	for r in range(4):
		assert_eq(d.grid[r].length(), 8, "第 %d 行宽 8" % r)

func test_trailing_spaces_survive() -> void:
	## 这是最容易悄悄坏掉的一条：格式化/日志/编辑器一 strip 就没了。
	var d := TerraTxt.parse(_sample())
	assert_true(d.ok, str(d.error))
	assert_eq(d.grid[1], "..~~    ", "第二行的尾部 4 个空格必须原样保留")
	# 下标 0,1 是 '.'，2,3 是 '~'，4..7 是尾部空格
	assert_true(not TerraTxt.is_solid(d.grid[1][0]), "下标 0 是 '.'")
	assert_true(TerraTxt.is_solid(d.grid[1][2]), "下标 2 是 '~'，算实心")
	assert_true(not TerraTxt.is_solid(d.grid[1][5]), "下标 5 是尾部空格，算空")
	assert_true(not TerraTxt.is_solid(d.grid[1][7]), "下标 7 还是空格")

func test_symbol_summary() -> void:
	var d := TerraTxt.parse(_sample())
	assert_true(d.ok, str(d.error))
	assert_eq(d.symbols.size(), 2, "汇总里有两个符号")
	assert_eq(d.symbols[0].char, ".", "第一个是 '.'")
	assert_eq(d.symbols[0].name, "Grass", "名字")
	assert_eq(d.symbols[0].color, "#4a7", "颜色")
	assert_eq(d.symbols[0].category, "Land", "分类")
	assert_eq(d.symbols[1].char, "~", "第二个是 '~'")

func test_rejects_wrong_width() -> void:
	## 宽度不对必须**明确报错**，不能默默接受 —— 默默接受就会画出一张歪地图。
	var rows := _sample().split("\n")
	rows[8] = "......"          # 8 -> 6
	var d := TerraTxt.parse("\n".join(rows))
	assert_true(not d.ok, "宽度不对应当失败")
	assert_true(d.error.contains("宽度"), "错误信息要指出宽度，实际：" + d.error)

func test_rejects_missing_tile_size() -> void:
	var rows := _sample().split("\n")
	rows[5] = "Project: PHO"    # 把 Tile size 行顶掉
	var d := TerraTxt.parse("\n".join(rows))
	assert_true(not d.ok, "没有 Tile size 就不知道尺寸，必须失败")
	assert_true(d.error.contains("Tile size"), "错误信息要提到 Tile size：" + d.error)

func test_is_solid_rule() -> void:
	assert_true(not TerraTxt.is_solid(" "), "空格是空")
	assert_true(not TerraTxt.is_solid("."), "'.' 是空")
	assert_true(TerraTxt.is_solid("~"), "'~' 实心")
	assert_true(TerraTxt.is_solid("#"), "'#' 实心")
	assert_true(TerraTxt.is_solid("="), "'=' 实心")
