@tool
class_name GlyphArt
extends GlyphGrid
## 一个对象的**贴图层**。
##
## 挂在对象下面、和工程层（根节点：脚本 + size 判定）**平行**：
##
##     SavePoint      <- 工程层：行为 + 判定框（size 在根上）
##     └── Art        <- 贴图层：这一小块字符外观
##
## 这样三件事同时成立：
##   - 贴图和判定**各自独立改**（改根节点的 size 不影响外观；改 Art 的字符不影响判定）
##   - 整个对象在父场景里**只是一个节点**，移动/复制/删除都是整体
##   - 复用 = 把这个 .tscn 实例化，改一次所有实例跟着变
##
## 字符画是本作的外观语言，所以"贴图"就是一小块字符网格，不是位图。

## 外观字符（多行，一行一串）。空行合法，尾部空格也算内容。
@export_multiline var text: String = "":
	set(v):
		text = v
		if is_inside_tree():
			rebuild()

func _ready() -> void:
	if font == null:
		font = ThemeDB.fallback_font
	rebuild()

func rebuild() -> void:
	var lines: Array = []
	for row in text.split("\n"):
		lines.append(row)
	set_text(lines)
	# 以节点原点为中心
	origin = Vector2(-float(lines.size() > 0 and String(lines[0]).length() or 0) * 0.5 * cell_size.x,
		-float(lines.size() - 1) * 0.5 * cell_size.y)
