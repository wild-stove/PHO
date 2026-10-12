class_name TreeSource
extends RefCounted
## 整棵树 —— **唯一的源**。**树就是地图。**
##
## 尺寸与生成规则见 ⟨PHO/技术路线_v2.md⟩ 五点九（照用户的模型重算过）：
##   整棵树 260 x 2040 格 = 3120 x 36720 px = 2.4 屏宽 x 51 屏高
##   可玩的七张图加起来只占 **33.3%** —— 这就是「比所有地图拼起来大几倍」
##   远景 = 整棵树按小字符滚动；每张可玩地图 = 它的一个**裁切窗口**
##
## **确定性**：没有随机数，同一个坐标永远同一个字符。
## 所以不需要把 53 万个格子打包进项目 —— 按需算（远景本来就是窗口式）。
##
## ⚠️ 只用**实测有字**的字符（见 tests/test_font.gd 的 ART_VOCAB）。

## ⚠️ **树的生成不受贴图尺寸影响**（用户纠正）：侧枝该长就长。
## 贴图只要做到「**边在摄像机视野之外**」就够了 —— 不需要包住整棵树。
## 于是树枝超出贴图是完全正常的：玩家看不到贴图的边，看到的是「枝伸出屏幕」。
## （我一度为了"装进贴图"把树缩短，那是过度修正，已撤销。）
const W := 260
const H := 2040
const BASE_Y := H - 1
const TRUNK_X := W / 2
## 数学密度梯度：按着墨量从轻到重。明暗是**算出来的**（按到表面的距离），不是撒的。
const RAMP := ["·", "•", "¤", "§", "¶", "†", "‡", "∈", "∋", "α", "β", "ε", "ν", "ρ", "σ", "∂", "Σ", "Φ", "Ψ", "Ω", "▓", "█"]
const NEEDLE := ["╱", "╲", "│"]

## 侧枝：迎客松式 —— 主干 + **少而长、强烈偏侧**的侧枝。
## 每条存 {y, dir, len}，查询时用 O(1) 反推它在不在。
static var _branches: Array = []

static func _ensure() -> void:
	if not _branches.is_empty():
		return
	for i in range(10):
		var t := float(i) / 9.0
		_branches.append({
			"y": BASE_Y - 120 - int(t * float(BASE_Y - 320)),
			"dir": -1 if i % 2 == 0 else 1,
			"len": int(110.0 * (1.0 - t * 0.7)),
		})
	# 招牌长枝：底部三分之一处向左探出去
	_branches.append({"y": int(BASE_Y * 0.66), "dir": -1, "len": 125})

## 主干在某个高度的中心 x。
static func trunk_x(y: float) -> float:
	return float(TRUNK_X) + sin((float(BASE_Y) - y) / 90.0) * 6.0

## 主干在某个高度的半宽。
##
## 用户要求：**主干要半屏左右粗细**（屏幕 107 格 -> 约 50 格宽 -> 半宽 ~25），
## **上下粗细要有变化**，而且**侧枝和主干的衔接不能突兀**。
const TRUNK_BASE_HALF := 26.0    ## 基部半宽（约 52 格宽 ≈ 半屏）
const TRUNK_TOP_HALF := 9.0      ## 顶部半宽（约 18 格）
const FILLET_H := 52.0           ## 侧枝根部向外鼓的范围（格）

static func trunk_half(y: float) -> int:
	if y < 20.0 or y > float(BASE_Y):
		return 0
	# ⚠️ 方向：y=0 是**树顶**，y=BASE_Y 是**树根**。所以 t 直接就是 y/BASE_Y。
	# （第一版写成了 1 - (y-20)/(BASE_Y-20)，把上下搞反了 —— 结果基部细、顶部粗，
	#   而且"裙摆"开在树顶。可玩范围里只变化 6 格，看着就是"不够粗也不变化"。）
	var t := clampf(y / float(BASE_Y), 0.0, 1.0)          # 0 = 顶，1 = 根
	# 用 pow 让收细集中在上半段，看起来更像真的树干（不是直锥）
	var half := TRUNK_TOP_HALF + (TRUNK_BASE_HALF - TRUNK_TOP_HALF) * pow(t, 1.4)
	# **衔接不突兀**：侧枝根部的树干向外鼓出来，形成腋部
	for b in _branches:
		var d := absf(y - float(b["y"]))
		if d < FILLET_H:
			half += 4.0 * (1.0 - d / FILLET_H)
	if t > 0.97:
		half += (t - 0.97) * 900.0                       # 最底部的裙摆
	return maxi(1, int(round(half)))

## 某个世界树坐标上画什么字符。空格 = 空。
static func char_at(x: float, y: float) -> String:
	_ensure()
	if y < 0.0 or y >= float(H) or x < 0.0 or x >= float(W):
		return " "
	# 侧枝比主干**晚**画：这样腋部的外鼓不会被枝体盖掉，衔接看着才连续
	# ---- 主干与侧枝**取并集** ----
	# 用户给的模型：主干和侧枝是**两个近似圆柱互相镶嵌**。
	# 所以每个格子要算它"在主干里有多深"、"在各侧枝里有多深"，**取最大**那个。
	# （第一版是主干先判断、直接 return —— 于是侧枝永远画不进主干内部，
	#   看着就像"枝从主干边上长出来"，衔接不自然。截面的满填充必须延伸到主干内部。）
	var best := 0.0
	var half := trunk_half(y)
	if half > 0:
		var off := absf(x - trunk_x(y))
		if off <= float(half):
			best = maxf(best, 1.0 - off / float(half))
	# ---- 侧枝 ----
	for b in _branches:
		var by: int = b["y"]
		var dir: int = b["dir"]
		var ln: int = b["len"]
		# 该高度下这条枝的 x（沿枝反向 O(1) 求 s）
		var s := (x - float(TRUNK_X)) * float(dir)          # 0 = 根部
		if s < 0.0 or s > float(ln):
			continue
		var u := s / float(ln)
		var cy := float(by) + sin(u * PI * 0.5) * 9.0 - u * 5.0
		var hb := maxi(2, int(round(14.0 * (1.0 - u)) + 2))   # 侧枝也加粗（用户要求）
		var dy := absf(y - cy)
		if dy <= float(hb):
			var e2 := dy / float(hb)
			best = maxf(best, (1.0 - e2 * e2) * 0.94)      # 略低于主干，主干的芯更实
		# ---- 梢头扁扇形松针 ----
		if s > float(ln) - 26.0:
			var dx2 := x - (float(TRUNK_X) + float(dir) * float(ln))
			var ty := cy
			if absf(dx2) <= 26.0 and y <= ty and y >= ty - 7.0:
				var row := int(round(ty - y))
				if row >= 1:
					return NEEDLE[0] if dx2 < 0.0 else NEEDLE[1]
	if best <= 0.0:
		return " "
	return RAMP[clampi(int(round(best * 21.0)), 0, RAMP.size() - 1)]

## 可玩地图在树上的纵向窗口（**单位：树格**）。
##
## 不写死数字，**算出来** —— 旧的写死版写的是 19520 这种值，而整棵树只有 2040 格，
## 自相矛盾（那是更早那套 36000px 设计的残留）。现在：七段自下而上排，
## 段间留**等宽缺口**（那些缺口就是「被跳过的距离」，远景滑过去时看得见）。
const PLAY_ORDER := ["lv0_root", "lv0_trunk_low", "lv0_lower", "lv0_trunk_mid", "lv0_mid", "lv0_trunk_high", "lv0_upper"]
const PLAY_H := {"lv0_root": 40, "lv0_trunk_low": 80, "lv0_lower": 120, "lv0_trunk_mid": 100,
	"lv0_mid": 140, "lv0_trunk_high": 120, "lv0_upper": 80}
const BOTTOM_MARGIN := 20

static var _bands: Dictionary = {}

## 返回 {map_id: Vector2(y0, height)}，**树格**单位。
static func bands() -> Dictionary:
	if not _bands.is_empty():
		return _bands
	var total := 0
	for k in PLAY_ORDER:
		total += int(PLAY_H[k])
	var gaps := PLAY_ORDER.size() - 1
	var gap := float(H - BOTTOM_MARGIN - total) / float(gaps + 1)   # 顶上也留一段
	var y := float(H - BOTTOM_MARGIN)
	# 自下而上
	for i in range(PLAY_ORDER.size()):
		var id: String = PLAY_ORDER[i]
		var h: int = PLAY_H[id]
		y -= float(h)
		_bands[id] = Vector2(y, float(h))
		y -= gap
	return _bands
