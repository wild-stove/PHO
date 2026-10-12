@tool
extends McpTestSuite
## TERRASCII 纯文本导出的解析器。
##
## 样例是**照源码里的生成逻辑手搓的**（PHOrpg/tools/terrascii/index.html 的
## buildSelectedMapTextExport / mapToTextLayer / symbolSummaryLines），
## 不是凭印象写的格式。

func suite_name() -> String:
	return "terrascii"

# （补一句注释以取回诊断：edit 不返回诊断，script_patch 返回。）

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
	## 要点是**尾部空格属于地图内容**：它长度 8、末 4 个是空格。
	## 这里**故意不再断言"某字符算不算实心"** —— 能不能站由独立的碰撞箱决定，
	## 不由字符决定，所以解析器不提供这类判断（见 test_no_solid_rule_exists）。
	assert_eq(d.grid[1].length(), 8, "宽度必须是 8，不能被 strip 成 4")
	assert_eq(d.grid[1].substr(4), "    ", "尾部 4 个空格原样在")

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

func _block_sample() -> String:
	## 10 格宽 x 6 格高。
	##   - 第 1..2 行、第 1..3 列 是一块 3x2 的 'D'（一个门）
	##   - 第 4 行第 6 列 单格 'D' 后面跟别的东西 -> 形状不满外接矩形，**不该**算物体
	var rows := [
		"TERRASCII SELECTED MAP EXPORT",
		"Project: PHO",
		"Exported: 2026-01-01T00:00:00.000Z",
		"Map: [0,1]",
		"Layer: Structures",
		"Tile size: 10x6 cells",
		"",
		"=== Map [0,1] ===",
		"#........#",
		"#.DDD....#",
		"#.DDD....#",
		"#.....D..#",
		"#........#",
		"#........#",
		"",
		"=== Symbol Summary ===",
		"[Structures]",
		"# = Wall | #666 | Buildings",
		"D = Door | #fc0 | Features",
		"",
	]
	return "\n".join(rows)

func test_finds_one_rectangular_block() -> void:
	var d := TerraTxt.parse(_block_sample())
	assert_true(d.ok, str(d.error))
	var blocks := TerraTxt.find_blocks(d.grid, "D")
	# 3x2 那一片算物体；第 4 行那个孤立单格 'D' 因为太小被跳过（见 OBJECT_MIN_W/H）
	assert_eq(blocks.size(), 1, "只有 3x2 那片算物体，单格那处应被跳过（实际 " + str(blocks.size()) + " 块）")
	assert_eq(blocks[0].rect, Rect2i(2, 1, 3, 2), "块的位置与大小")
	assert_eq(blocks[0].cells, 6, "6 格")

func test_block_is_not_a_single_cell() -> void:
	## 这条是在守「特定物体不该是单个字符」这个决定：
	## 单格在 107x40 格的画面里读不出来，所以**有意放置的物体必须是块**。
	var d := TerraTxt.parse(_block_sample())
	var blocks := TerraTxt.find_blocks(d.grid, "D")
	for b in blocks:
		assert_true(b.rect.size.x * b.rect.size.y > 1, "物体不该是单格")

# ---------------------------------------------------------------- 图层角色

func test_layer_roles() -> void:
	assert_eq(TerraTxt.role_of("Terrain"), TerraTxt.ROLE_ART, "Terrain 是前景美术")
	assert_eq(TerraTxt.role_of("Structures"), TerraTxt.ROLE_COLLISION, "Structures 是碰撞")
	assert_eq(TerraTxt.role_of("Underground"), TerraTxt.ROLE_OBJECT, "Underground 是物体")
	assert_eq(TerraTxt.role_of("我自己乱改的层名"), "", "认不出来的层名要给空串，不能瞎猜")

func test_no_solid_rule_exists() -> void:
	## 守一条**否定式**的设计决定：解析器不该提供"哪些字符能踩"。
	## 能不能站由独立的大矩形碰撞箱决定，前景只负责把它画给玩家看。
	## 一旦有了 is_solid()，后来的人就会再从美术反推碰撞，两边开始漂。
	## TerraTxt extends RefCounted，没有 free()（那是 Node 的）—— 这里只用完就丢。
	var t := TerraTxt.new()
	assert_true(not t.has_method("is_solid"), "不该存在 is_solid()")
	assert_true(not t.has_method("collision_rects"), "不该存在 collision_rects()")

func test_thin_walls_are_terrain_not_objects() -> void:
	## '#' 那两列是 1x6 的墙：虽然是实心矩形，但**宽只有 1 格**，按最小块规则不算物体。
	## 这条守的是「特定物体是一块字符组」这个决定 —— 地形可以细，物体不能细。
	var d := TerraTxt.parse(_block_sample())
	var blocks := TerraTxt.find_blocks(d.grid, "#")
	assert_eq(blocks.size(), 0, "1 格宽的墙是地形，不该被当成物体（实际 " + str(blocks.size()) + " 块）")
	## 把门槛放宽到 1x1 就能看见它们 —— 说明过滤的是尺寸，不是"漏了"
	var loose := TerraTxt.find_blocks(d.grid, "#", 1, 1)
	assert_eq(loose.size(), 2, "放宽后应能找出两列墙，实际 " + str(loose.size()) + " 块")
	assert_eq(loose[0].rect.size, Vector2i(1, 6), "墙是 1x6")

## 原来的 test_is_solid_rule 已删：那条规则本身被否掉了（见 test_no_solid_rule_exists）。
