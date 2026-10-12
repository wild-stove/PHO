class_name TreeSource
extends RefCounted
## 整棵树 —— **唯一的源**。**树就是地图。**（尺寸见 ⟨PHO/技术路线_v2.md⟩ 五点九/五点十一）

const W := 5600
const H := 2040
const BASE_Y := H - 1
const TRUNK_X := W / 2

## 数学密度梯度：按着墨量从轻到重。明暗按**到表面的距离**算，不是撒的。
const RAMP := ["·", "•", "¤", "§", "¶", "†", "‡", "∈", "∋", "α", "β", "ε", "ν", "ρ", "σ", "∂", "Σ", "Φ", "Ψ", "Ω", "▓", "█"]

## 主干加粗 5 倍（用户要求）。
const TRUNK_BASE_HALF := 130.0
const TRUNK_TOP_HALF := 45.0
const FILLET_H := 52.0

## 主枝 7 条（用户定：14 太多，7 够）。
## **刻意不用等差数列**：长度和高度都手写，间隔忽大忽小，看着才像真的。
## 第 1 条抬高到离地面 BASE_Y-300（原来 BASE_Y-80，离地太近）。
const BRANCH_SPECS := [
	{"len": 2675.0, "dy": 390.0, "dir": -1},    # 地面到第一侧枝再多 30%（原 300）
	{"len": 2050.0, "dy": 520.0, "dir": 1},
	{"len": 1720.0, "dy": 760.0, "dir": -1},
	{"len": 1180.0, "dy": 1010.0, "dir": 1},
	{"len": 1500.0, "dy": 1240.0, "dir": -1},   # 夹一条比上一条更长的，打破规整
	{"len": 860.0, "dy": 1500.0, "dir": 1},
	{"len": 640.0, "dy": 1730.0, "dir": -1},
]
const LEN_MAX := 2675.0

static var _branches: Array = []

static func _ensure() -> void:
	if not _branches.is_empty():
		return
	for s in BRANCH_SPECS:
		_branches.append({
			"y": int(float(BASE_Y) - float(s["dy"])),
			"dir": int(s["dir"]),
			"len": int(s["len"]),
		})

static func trunk_x(y: float) -> float:
	return float(TRUNK_X) + sin((float(BASE_Y) - y) / 90.0) * 6.0

## 主干半宽。⚠️ y=0 是**树顶**、y=BASE_Y 是**树根**。
const TRUNK_TIP_H := 200.0   ## 顶部收尖的高度范围

static func trunk_half(y: float) -> int:
	if y > float(BASE_Y):
		return 0
	var t := clampf(y / float(BASE_Y), 0.0, 1.0)
	var half := TRUNK_TOP_HALF + (TRUNK_BASE_HALF - TRUNK_TOP_HALF) * pow(t, 1.4)
	# 顶部收成**尖**：原来 y<20 直接归零，收束太突兀。
	# 现在在最后 TRUNK_TIP_H 格内用 pow 平滑收到 0，形成树梢。
	if y < TRUNK_TIP_H:
		half *= pow(clampf(y / TRUNK_TIP_H, 0.0, 1.0), 0.55)
	for b in _branches:
		var d := absf(y - float(b["y"]))
		if d < FILLET_H:
			half += 4.0 * (1.0 - d / FILLET_H)
	if t > 0.97:
		half += (t - 0.97) * 900.0
	return maxi(1, int(round(half)))

## 侧枝中心线。
## **弧度随长度缩放**（用户定）：最长的保持 0.20（弧度没问题），越短越平。
static func branch_cy(b: Dictionary, u: float) -> float:
	var ln: float = float(b["len"])
	var k := ln / LEN_MAX
	return float(b["y"]) - sin(u * PI * 0.85) * ln * 0.10 * k + u * u * ln * 0.20 * k

## 侧枝半宽。
## 用户反馈：**根部太粗、整体太细** —— 所以根部收到 26（原 46），
## 梢头加粗到 10（原 3），整条更均匀，不再是一根尖锥。
## 侧枝半宽。
## 用户要求：**根部粗细随侧枝长度变化** —— 长枝根部粗、短枝根部细，
## 而不是所有枝共用一个根部。梢头基本一致（都在 18 上下）。
static func branch_half(b: Dictionary, u: float) -> int:
	var k := float(b["len"]) / LEN_MAX            # 0..1，越长越接近 1
	var root := lerpf(20.0, 78.0, k)
	return maxi(8, int(round(lerpf(root, 18.0, pow(u, 0.7)))))

## 某个世界树坐标上画什么字符。空格 = 空。
static func char_at(x: float, y: float) -> String:
	_ensure()
	if y < 0.0 or y >= float(H) or x < 0.0 or x >= float(W):
		return " "
	var best := 0.0
	var half := trunk_half(y)
	if half > 0:
		var off := absf(x - trunk_x(y))
		if off <= float(half):
			best = maxf(best, 1.0 - off / float(half))
	for b in _branches:
		var dir: int = b["dir"]
		var ln: float = float(b["len"])
		var s := (x - float(TRUNK_X)) * float(dir)
		if s < 0.0 or s > ln:
			continue
		var u := s / ln
		var hb := branch_half(b, u)
		var dy := absf(y - branch_cy(b, u))
		if dy <= float(hb):
			var e2 := dy / float(hb)
			best = maxf(best, (1.0 - e2 * e2) * 0.93)
	# 叶簇暂时全部去掉（用户要求先看骨架）
	if best <= 0.0:
		return " "
	return RAMP[clampi(int(round(best * 21.0)), 0, RAMP.size() - 1)]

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
