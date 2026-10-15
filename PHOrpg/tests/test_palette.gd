@tool
extends McpTestSuite
## 调色板契约：**不许缺字 / 档位墨量单调且与实测一致 / 树皮条长度 0.25~0.5 屏**。
##
## 为什么要有这个套件：本作画面全是字符 —— 缺字是豆腐块（代码不报错、测试不失败，只有人眼看得见），
## 而「越实越亮」必须靠**实测墨量**保证（旧的平线 RAMP 就是反例：越实反而越暗）。
## 换字符 / 改字体 / 动树皮参数，这个套件必须仍然通过。

const FONT_SIZE := 16
const TOL := 0.01

func suite_name() -> String:
	return "palette"

func test_no_missing_glyphs() -> void:
	var bad := ""
	for pair in [["FILL", ArtPalette.FILL], ["LEAF", ArtPalette.LEAF], ["BARK", ArtPalette.BARK]]:
		for e in pair[1]:
			if ArtPalette.ink(String(e[0]), FONT_SIZE) <= 0.0:
				bad += "%s:%s " % [String(pair[0]), String(e[0])]
	assert_eq(bad, "", "调色板里有字体没有的字符（会成豆腐块）：" + bad)

func test_fill_is_monotone_and_matches_measurement() -> void:
	_check("FILL", ArtPalette.FILL, true)

func test_leaf_is_monotone_and_matches_measurement() -> void:
	_check("LEAF", ArtPalette.LEAF, false)

func test_fill_starts_near_solid() -> void:
	assert_gt(float(ArtPalette.FILL[0][1]), 0.9, "填充最实的一档必须接近实心")

func test_bark_is_lighter_than_fill() -> void:
	var msg := ""
	for e in ArtPalette.BARK:
		var v := ArtPalette.ink(String(e[0]), FONT_SIZE)
		if v > 0.20:
			msg += "%s(%.3f) " % [String(e[0]), v]
	assert_eq(msg, "", "树皮符号太重，会盖过填充：")

func test_bark_strip_length_is_quarter_to_half_screen() -> void:
	var screen := float(TreeSource.SCREEN_COLS)
	assert_true(float(ArtPalette.BARK_SEG_MIN) >= screen * 0.25 - 0.5,
		"树皮条最短要 0.25 屏：%d / %.1f" % [ArtPalette.BARK_SEG_MIN, screen])
	assert_true(float(ArtPalette.BARK_SEG_MAX) <= screen * 0.5 + 0.5,
		"树皮条最长只能 0.5 屏：%d / %.1f" % [ArtPalette.BARK_SEG_MAX, screen])
	assert_true(ArtPalette.BARK_PITCH_MIN >= 2 and ArtPalette.BARK_PITCH_MAX <= 12,
		"树皮条周期要在 2~12 格")

func test_line_chars_are_thin() -> void:
	var msg := ""
	for ch in ArtPalette.LINE:
		var v := ArtPalette.ink(String(ch), FONT_SIZE)
		if v <= 0.0:
			msg += "%s 缺字 " % String(ch)
		elif v > 0.16:
			msg += "%s(%.3f) 太实 " % [String(ch), v]
	assert_eq(msg, "", "细线档里有问题字符：")

func test_fill_and_bark_are_disjoint() -> void:
	var msg := ""
	for e in ArtPalette.BARK:
		for f in ArtPalette.FILL:
			if String(e[0]) == String(f[0]):
				msg += String(e[0])
	assert_eq(msg, "", "填充与树皮共用了字符（没法判定这一格是填充还是纹理）：" + msg)

func test_no_duplicate_chars() -> void:
	var msg := ""
	for pair in [["FILL", ArtPalette.FILL], ["LEAF", ArtPalette.LEAF], ["BARK", ArtPalette.BARK]]:
		var seen := {}
		for e in pair[1]:
			var ch := String(e[0])
			if seen.has(ch):
				msg += "%s 里 %s 重复 " % [String(pair[0]), ch]
			seen[ch] = true
	assert_eq(msg, "", "调色板有重复字符：")

## 单调 + 表里的数与现测一致（表过期 = 亮度不可预测）
func _check(name: String, tbl: Array, strict: bool) -> void:
	var prev := 2.0
	var msg := ""
	for e in tbl:
		var ch := String(e[0])
		var v := float(e[1])
		if strict and not (v < prev):
			msg += "%s 不严格递减 " % ch
		elif not strict and v > prev + 0.000001:
			msg += "%s 不递减 " % ch
		prev = v
		var now := ArtPalette.ink(ch, FONT_SIZE)
		if absf(now - v) > TOL:
			msg += "%s 表 %.3f 现测 %.3f " % [ch, v, now]
	assert_eq(msg, "", name + " 有问题：" + msg)
