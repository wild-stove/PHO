@tool
extends McpTestSuite
## 侧枝接主干：**不许「直接拼上去」**（用户提过两次，钉死）。
##
## 口径（只看**画出来的字符**）：
##   1. 侧枝根部要先有一段**没有树皮**的「焊缝」—— 两个近似圆柱浸入深度接近的地方；
##   2. 焊缝之外必须有树皮（否则纹理等于被关掉）；
##   3. 填充的墨量步长不能太大，否则并集的梯度会量化成看得见的接缝。
##
## 实测基线（tools/probe_joint.gd）：7 条大枝里 6 条中心线上有树皮，首条出现在 s=8~118；
## b5 被 b4 的焊缝吃掉了（两条枝相交，属正确行为）。主干同符号最长 43 格。
## ⚠ 若本套件在编辑器里报「有焊缝的侧枝太少：0」，先确认不是**编辑器脚本缓存陈旧**：
## 真源在磁盘上（无头进程直接读盘），权威数字用 ⟨tools/probe_joint.gd⟩ 复现：
## 干净进程实测 有焊缝 5/7、有树皮 5/7（阈值 4）。重启编辑器后本套件应与之一致。
func suite_name() -> String:
	return "junction"

func setup() -> void:
	TreeSource._ensure()

const WELD_MIN := 6.0
const BRANCH_OK_MIN := 4
const INK_TOL := 0.13

## 焊缝：只看**枝的中心线**。跨越整个枝宽去找纹理没有意义 ——
## 枝外围的点主干更深，那里出现的是主干自己的纹理（本来就该有）。
## 焊缝（两个圆柱浸入深度接近的地方）：**不画长条，撒 1/3 伪随机字符**。
## 所以判据是两条：密度在 1/3 量级、且**连续段短**（成条就说明长条没褪干净）。
func test_weld_is_sparse_speckle_not_strips() -> void:
	var stride := TreeSource.NSAMP + 1
	var tot := 0
	var hit := 0
	var maxrun := 0
	var msg := ""
	for i in range(TreeSource._nb):
		var dir := float(TreeSource._b_dir[i])
		var ln := float(TreeSource._b_len[i])
		var run := 0
		var st := 0.0
		while st <= ln * 0.4:
			var u := st / ln
			var f := u * float(TreeSource.NSAMP)
			var k := clampi(int(f), 0, TreeSource.NSAMP - 1)
			var fr := f - float(k)
			var bl := i * stride + k
			var cy := TreeSource._b_cy[bl] * (1.0 - fr) + TreeSource._b_cy[bl + 1] * fr
			var px := float(TreeSource.TRUNK_X) + dir * st
			var ft := TreeSource._feature_at(px, cy)
			if float(ft.get("ink", 0.0)) - float(ft.get("sec", 0.0)) < ArtPalette.BARK_WELD:
				tot += 1
				var ch := TreeSource.char_at(px, cy)
				if ch != " " and ch != ArtPalette.fill_for(TreeSource._struct_ink(px, cy), px, cy):
					hit += 1
					run += 1
					maxrun = maxi(maxrun, run)
				else:
					run = 0
			st += 1.0
	assert_gt(float(tot), 15.0, "焊缝格太少（%d），判据没意义" % tot)
	var d := float(hit) / float(maxi(1, tot))
	assert_true(d >= 0.10 and d <= 0.60, "焊缝字符密度 %.2f 不在 1/3 量级" % d)
	assert_true(float(maxrun) <= 6.0, "焊缝里出现长条（最长 %d 格），应该只是稀疏字符" % maxrun)

## 焊缝之外，侧枝上必须有真正的**长条**（连续段 >= 8 格）。
func test_branches_get_real_strips_away_from_the_weld() -> void:
	var stride := TreeSource.NSAMP + 1
	var ok := 0
	for i in range(TreeSource._nb):
		var dir := float(TreeSource._b_dir[i])
		var ln := float(TreeSource._b_len[i])
		var run := 0
		var best := 0
		var st := 0.0
		while st <= ln * 0.5:
			var u := st / ln
			var f := u * float(TreeSource.NSAMP)
			var k := clampi(int(f), 0, TreeSource.NSAMP - 1)
			var fr := f - float(k)
			var bl := i * stride + k
			var cy := TreeSource._b_cy[bl] * (1.0 - fr) + TreeSource._b_cy[bl + 1] * fr
			var px := float(TreeSource.TRUNK_X) + dir * st
			var ch := TreeSource.char_at(px, cy)
			if ch != " " and ch != ArtPalette.fill_for(TreeSource._struct_ink(px, cy), px, cy):
				run += 1
				best = maxi(best, run)
			else:
				run = 0
			st += 1.0
		if best >= 8:
			ok += 1
	assert_gt(float(ok), 3.0, "有长条的侧枝太少（%d）" % ok)

func test_trunk_keeps_its_bark() -> void:
	var n := 0
	for i in range(900):
		if _is_bark_at(2800.0, 1100.0 + float(i), TreeSource.char_at(2800.0, 1100.0 + float(i))):
			n += 1
	assert_gt(float(n), 50.0, "主干上的树皮太少（%d），纹理被误关了" % n)

func test_strip_runs_are_long_enough_to_read_as_grooves() -> void:
	var run := 0
	var mx := 0
	var last := ""
	for i in range(900):
		var ch := TreeSource.char_at(2800.0, 1100.0 + float(i))
		if _is_bark_at(2800.0, 1100.0 + float(i), ch):
			run = (run + 1) if ch == last else 1
			last = ch
			mx = maxi(mx, run)
		else:
			run = 0
			last = ""
	assert_gt(float(mx), 12.0, "树皮同符号连续段只有 %d 格，太短会像噪点" % mx)

## 填充的**空间平滑性**：逐格取墨量（跳过树皮格），再看 16 格窗口均值的相邻落差。
## 用窗口均值而不是相邻单格：填充带 ±1 档的抖动（故意的），单格比对会被抖动误报。
func test_fill_ink_is_smooth_across_the_joint() -> void:
	var m := _inkmap()
	var stride := TreeSource.NSAMP + 1
	var msg := ""
	for i in range(TreeSource._nb):
		var dir := float(TreeSource._b_dir[i])
		var ln := float(TreeSource._b_len[i])
		var acc := 0.0
		var cnt := 0
		var prev := -1.0
		var win := 0
		var st := 0.0
		while st <= ln * 0.3:
			var u := st / ln
			var f := u * float(TreeSource.NSAMP)
			var k := clampi(int(f), 0, TreeSource.NSAMP - 1)
			var fr := f - float(k)
			var bl := i * stride + k
			var cy := TreeSource._b_cy[bl] * (1.0 - fr) + TreeSource._b_cy[bl + 1] * fr
			var px := float(TreeSource.TRUNK_X) + dir * st
			var ch := TreeSource.char_at(px, cy)
			if not _is_bark_at(px, cy, ch):
				acc += float(m.get(ch, 0.5))
				cnt += 1
				if cnt >= 8:
					var mean := acc / float(cnt)
					if prev >= 0.0 and absf(mean - prev) > 0.15:
						msg += "枝%d 窗口%d 落差 %.3f " % [i, win, absf(mean - prev)]
					prev = mean
					win += 1
					acc = 0.0
					cnt = 0
			st += 2.0
	assert_eq(msg, "", "交界处填充密度有台阶（=看得见的接缝）：" + msg)

func _inkmap() -> Dictionary:
	var m := {}
	for tbl in [ArtPalette.FILL, ArtPalette.LEAF, ArtPalette.BARK]:
		for e in tbl:
			m[String(e[0])] = float(e[1])
	return m

## 判「这一格是不是树皮纹理」：用**同一份调色板**算一遍"纯填充本该是什么字符"，
## 不一样就是树皮。这样即使编辑器缓存的调色板是旧版（FILL/BARK 有重叠字符）也不会误判，
## 换字符、调整色板都不会让测试说谎。
func _is_bark_at(x: float, y: float, ch: String) -> bool:
	var best := TreeSource._struct_ink(x, y)
	return ch != ArtPalette.fill_for(best, x, y)
