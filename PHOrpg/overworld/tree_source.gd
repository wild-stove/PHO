class_name TreeSource
extends RefCounted
## 整棵树 —— **唯一的源**。**树就是地图。**
##
## 尺寸见 ⟨PHO/技术路线_v2.md⟩ 五点九、五点十一：
##   整棵树 5600 x 2040 格 = 67200 x 36720 px = **52 屏宽 x 51 屏高**
##   可玩的七张图加起来只占纵向的 33.3% —— 这就是「比所有地图拼起来大几倍」
##   远景 = 整棵树按小字符滚动；每张可玩地图 = 它的一个**裁切窗口**
##
## **大侧枝 10~25 屏**（用户定）-> 1070~2675 格。**必须远多于 4 条支线**，
## 否则每条大枝都对应一条可玩支线，树就成了功能区而不是自然物。
##
## **确定性**：没有随机数，同一个坐标永远同一个字符 —— 所以 1100 万格也能按需算。
## 只用**实测有字**的字符（见 tests/test_font.gd 的 ART_VOCAB）。

const W := 5600
const H := 2040
const BASE_Y := H - 1
const TRUNK_X := W / 2

## 数学密度梯度：按着墨量从轻到重。明暗按**到表面的距离**算，不是撒的。
const RAMP := ["·", "•", "¤", "§", "¶", "†", "‡", "∈", "∋", "α", "β", "ε", "ν", "ρ", "σ", "∂", "Σ", "Φ", "Ψ", "Ω", "▓", "█"]
const NEEDLE := ["╱", "╲", "│"]

const TRUNK_BASE_HALF := 26.0
const TRUNK_TOP_HALF := 9.0
const FILLET_H := 52.0
const BIG_BRANCH_COUNT := 14

static var _branches: Array = []

static func _ensure() -> void:
	if not _branches.is_empty():
		return
	for i in range(BIG_BRANCH_COUNT):
		var t := float(i) / float(BIG_BRANCH_COUNT - 1)      # 0 = 最下，1 = 最上
		_branches.append({
			"y": int(lerpf(float(BASE_Y) - 80.0, 340.0, t)),
			"dir": -1 if i % 2 == 0 else 1,
			"len": int(lerpf(2675.0, 1070.0, t)),            # 10~25 屏（107 格/屏）
		})

static func trunk_x(y: float) -> float:
	return float(TRUNK_X) + sin((float(BASE_Y) - y) / 90.0) * 6.0

## 主干半宽。⚠️ y=0 是**树顶**、y=BASE_Y 是**树根**，所以 t 直接就是 y/BASE_Y。
static func trunk_half(y: float) -> int:
	if y < 20.0 or y > float(BASE_Y):
		return 0
	var t := clampf(y / float(BASE_Y), 0.0, 1.0)
	var half := TRUNK_TOP_HALF + (TRUNK_BASE_HALF - TRUNK_TOP_HALF) * pow(t, 1.4)
	for b in _branches:
		var d := absf(y - float(b["y"]))
		if d < FILLET_H:
			half += 4.0 * (1.0 - d / FILLET_H)
	if t > 0.97:
		half += (t - 0.97) * 900.0
	return maxi(1, int(round(half)))

## 侧枝中心线：**先上扬后下垂**（形态修正）。u=0 根部，u=1 梢头。
static func branch_cy(b: Dictionary, u: float) -> float:
	var ln: float = float(b["len"])
	return float(b["y"]) - sin(u * PI * 0.85) * ln * 0.10 + u * u * ln * 0.20

## 侧枝半宽：根部很粗（用户要求「侧枝也加粗」），往梢头收细。
static func branch_half(b: Dictionary, u: float) -> int:
	return maxi(2, int(round(lerpf(46.0, 3.0, pow(u, 0.85)))))

## 某个世界树坐标上画什么字符。空格 = 空。
static func char_at(x: float, y: float) -> String:
	_ensure()
	if y < 0.0 or y >= float(H) or x < 0.0 or x >= float(W):
		return " "
	# ---- 主干与侧枝**取并集**（两个近似圆柱互相镶嵌）----
	var best := 0.0
	var half := trunk_half(y)
	if half > 0:
		var off := absf(x - trunk_x(y))
		if off <= float(half):
			best = maxf(best, 1.0 - off / float(half))
	for b in _branches:
		var dir: int = b["dir"]
		var ln: float = float(b["len"])
		var s := (x - float(TRUNK_X)) * float(dir)          # 0 = 根部
		if s < 0.0 or s > ln:
			continue
		var u := s / ln
		var hb := branch_half(b, u)
		if absf(y - branch_cy(b, u)) <= float(hb):
			var e2 := absf(y - branch_cy(b, u)) / float(hb)
			best = maxf(best, (1.0 - e2 * e2) * 0.93)      # 侧枝比主干略轻，别盖过主干的芯
		# ---- 叶簇：**大扇形松针盘**（原来只有 7 格，在 2040 格里等于没有）----
		if u > 0.78:
			var tip_x := float(TRUNK_X) + float(dir) * ln
			var tip_y := branch_cy(b, 1.0)
			var pw := 320.0
			var ph := 170.0
			var cx := tip_x - float(dir) * 180.0
			var cyy := tip_y - ph * 0.35
			var rx := absf(x - cx) / pw
			var ry := (y - cyy) / ph
			var rd := sqrt(rx * rx + ry * ry)
			if rd <= 1.0:
				var idx := clampi(int(round((1.0 - rd) * 21.0)), 1, RAMP.size() - 1)
				var hsh := int(round(x * 0.37)) * 31 + int(round(y * 0.53)) * 17
				if hsh % 4 == 0:
					return NEEDLE[0] if dir < 0 else NEEDLE[1]
				return RAMP[idx]
	if best <= 0.0:
		return " "
	return RAMP[clampi(int(round(best * 21.0)), 0, RAMP.size() - 1)]

## 可玩地图在树上的纵向窗口（单位：树格），**算出来**不写死。
const PLAY_ORDER := ["lv0_root", "lv0_trunk_low", "lv0_lower", "lv0_trunk_mid", "lv0_mid", "lv0_trunk_high", "lv0_upper"]
const PLAY_H := {"lv0_root": 40, "lv0_trunk_low": 80, "lv0_lower": 120, "lv0_trunk_mid": 100,
	"lv0_mid": 140, "lv0_trunk_high": 120, "lv0_upper": 80}
const BOTTOM_MARGIN := 20

static var _bands: Dictionary = {}

static func bands() -> Dictionary:
	if not _bands.is_empty():
		return _bands
	var total := 0
	for k in PLAY_ORDER:
		total += int(PLAY_H[k])
	var gap := float(H - BOTTOM_MARGIN - total) / float(PLAY_ORDER.size())
	var y := float(H - BOTTOM_MARGIN)
	for i in range(PLAY_ORDER.size()):
		var id: String = PLAY_ORDER[i]
		var h: int = PLAY_H[id]
		y -= float(h)
		_bands[id] = Vector2(y, float(h))
		y -= gap
	return _bands
