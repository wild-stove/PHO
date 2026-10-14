@tool
extends McpTestSuite
## 字体覆盖：**不许缺字**。
##
## 为什么要有这个套件：本作的画面**全是字符**，缺一个字符就是一个豆腐块，
## 而豆腐块是"看不出来"的 —— 代码不报错、测试不失败，只有人眼能看到。
## 之前就踩过：fallback 字体缺 ∮ 和 ∇，而设计里拿它们当单位名用。
##
## 所以这里用**交付的那份字体文件**去验，不依赖编辑器主题（编辑器里的
## ThemeDB.fallback_font 未必是项目字体）。
##
## **字体是锁死的，不要换**（用户 2026-10 定稿）：换字体就有缺字风险，而覆盖率是本项目
## 唯一的硬约束。**亮度问题不要走换字体/加字重的路**：
##   - 实测 `font_set_variation_coordinates({"wght":300~900})` 对本字体**完全无效**；
##   - `embolden` 有效（0.6 -> 墨量 +65%）但会把 █▓▒░ 密度阶梯压扁（▓ 0.40 -> 0.88）；
##   - **亮度 = 用字**：见 ⟨PHOrpg/tools/ink_palette.gd⟩ 量出的墨量表
##     （168 个美术字符里只有 17 个 ink≥0.15 能当填充，53 个 <0.06 只能当细线）。

const FONT_PATH := "res://fonts/NotoSansSC-VF.ttf"

## 美术词汇表：地形 / 叶簇 / 对象块 用的字符。
## **加新的美术字符时，必须加到这里** —— 否则测试拦不住豆腐块。
const ART_VOCAB := "中文字体测试" + \
	"αβγδεζηθλμνξπρστφχψω" + \
	"ΓΔΘΛΞΠΣΦΨΩ" + \
	"∫∂Σ∮∇" + \
	"=≠≈≤≥±×÷√∞ℓ∑∏" + \
	"·•§¶†‡¤¬" + \
	"→←↑↓↔⇔⇒⇐" + \
	"∀∃∈∋∉⊂⊃⊆⊇∩∪∅" + \
	"⊥∥∧∨¬⊕⊗⊙◎◉⊘" + \
	"≡≢≅" + \
	"█▉▊▋▌▍▎▏▀▄▐░▒▓" + \
	"■□▪▫◊●○◆◇" + \
	"─│┌┐└┘├┤┬┴┼╔╗╚╝║═╠╣╦╩╬" + \
	"╨╥╞╡╪╫╓╖╙╜╒╕╘╛╱╲╳" + \
	"A0=._-|#%@"

func suite_name() -> String:
	return "font"

func _font() -> FontFile:
	var f := load(FONT_PATH) as FontFile
	return f

func test_project_font_points_at_the_shipped_file() -> void:
	var v := String(ProjectSettings.get_setting("gui/theme/custom_font", ""))
	assert_eq(v, FONT_PATH,
		"项目字体必须指向交付的那份 —— 游戏里所有字符都是用它画的。实际：" + v)

func test_shipped_font_loads() -> void:
	var f := _font()
	assert_true(f != null, "字体加载失败：" + FONT_PATH)
	assert_true(f.get_font_name() != "", "字体没有名字，可能不是有效字体文件")

func test_art_vocabulary_has_no_missing_glyph() -> void:
	var f := _font()
	if f == null:
		return
	var miss := ""
	for ch in ART_VOCAB:
		if not f.has_char(ch.unicode_at(0)):
			miss += ch
	assert_eq(miss, "", "美术词汇表里有缺字（会显示成豆腐块）：" + miss)

func _display_names() -> Array:
	## 从数据文件里抓 display_name —— 那些**会真的显示在游戏里**。
	var out: Array = []
	for dir in ["res://data/npc/", "res://data/items/"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for fn in d.get_files():
			if not fn.ends_with(".tres"):
				continue
			var fa := FileAccess.open(dir + fn, FileAccess.READ)
			if fa == null:
				continue
			var txt := fa.get_as_text()
			fa.close()
			for line in txt.split("\n"):
				var t := line.strip_edges()
				if t.begins_with("display_name = "):
					var v := t.substr(15).strip_edges()
					if v.begins_with('"') and v.ends_with('"'):
						v = v.substr(1, v.length() - 2)
					out.append({"file": fn, "name": v})
	return out

func test_every_display_name_renders() -> void:
	## 这一条是专门为「∮ / ∇ 缺字」那类事故写的：
	## 单位名会显示在战斗里，缺字就是豆腐块，而代码不会报错。
	var f := _font()
	if f == null:
		return
	var names := _display_names()
	assert_true(names.size() > 0, "没读到任何 display_name，检查路径")
	var bad: Array = []
	for n in names:
		for ch in String(n.name):
			if not f.has_char(ch.unicode_at(0)):
				bad.append("%s (%s)" % [n.name, n.file])
				break
	assert_eq(bad.size(), 0, "这些 display_name 里有缺字：\n" + "\n".join(bad))
