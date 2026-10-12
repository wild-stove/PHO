class_name TreeSource
extends RefCounted
## 整棵树 —— **唯一的源**。**树就是地图。**（尺寸见 ⟨PHO/技术路线_v2.md⟩ 五点九/五点十一）

const W := 5600
const H := 2040
const BASE_Y := H - 1
const TRUNK_X := W / 2

## 数学密度梯度：按着墨量从轻到重。明暗按**到表面的距离**算，不是撒的。
const RAMP := ["·", "•", "¤", "§", "¶", "†", "‡", "∈", "∋", "α", "β", "ε", "ν", "ρ", "σ", "∂", "Σ", "Φ", "Ψ", "Ω", "▓", "█"]
## 松针/叶脉用的定向笔触。⚠️ 重写骨架版时漏了这个常量，
## 而 _leaf_at 一直在用它 —— 结果一直 "Identifier NEEDLE not declared"，游戏启动就 break。
const NEEDLE := ["╱", "╲", "│"]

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

## ------------------------------------------------------------------ 小枝
## 用户：「大枝还要有小枝，才方便加叶」。
## 大枝上再分出一层**小枝**（朝外上方长、末端回收），叶将来长在小枝上，
## 这样树冠才有内部结构，而不是挂在几根光杆上。
## 数量/位置/长度/角度都用确定性哈希错开 —— 不做整齐排布。
static var _twigs: Array = []
## 出图开关：关掉就只有树枝稿（便于分开评审骨架与叶）。
static var leaves_enabled := false   ## 先只看树枝稿（叶长在小枝上才自然，等小枝做好再加叶）

static func _ensure() -> void:
	if not _branches.is_empty():
		return
	for s in BRANCH_SPECS:
		var bb := {"y": int(float(BASE_Y) - float(s["dy"])), "dir": int(s["dir"]), "len": int(s["len"])}
		# 预先算这条枝的 y 范围（中心线 ± 最大半宽），供 char_at 做一行预筛
		var ln0: float = float(bb["len"])
		var lo := 1e9
		var hi := -1e9
		for k in range(17):
			var uu := float(k) / 16.0
			var cyy := float(bb["y"]) - sin(uu * PI * 0.85) * ln0 * 0.10 * (ln0 / LEN_MAX) + uu * uu * ln0 * 0.20 * (ln0 / LEN_MAX)
			lo = minf(lo, cyy)
			hi = maxf(hi, cyy)
		bb["y0"] = int(lo) - 90
		bb["y1"] = int(hi) + 90
		_branches.append(bb)
	# 小枝：每条大枝上分 3~5 条，位置/长度/角度都不整齐
	for bi in range(_branches.size()):
		var b: Dictionary = _branches[bi]
		var ln: float = float(b["len"])
		var n := 3 + (bi % 3)
		for ti in range(n):
			var hh := (bi * 31 + ti * 17) * 7919
			var u0 := 0.30 + 0.62 * (float(hh % 100) / 100.0)
			var up := 0.55 + 0.85 * (float((hh / 7) % 100) / 100.0)
			var tl := ln * (0.09 + 0.17 * (float((hh / 13) % 100) / 100.0))
			var t := {
				"b": bi, "u0": u0, "up": up, "len": tl,
				"side": 1 if (hh % 2 == 0) else -1,
			}
			# **包围盒预筛**：不加这个，每个格子都要遍历全部小枝做矢量运算，
			# 178k 格 x 28 条 = 500 万次，渲染和远景都会被拖死（已踩过两次）。
			# 初值必须是**非负尺寸**：Rect2(1e9,1e9,-1e9,-1e9) 会触发
			# "Rect2 size is negative" 每帧刷屏，而且 expand 的行为也不可靠。
			var bb := Rect2(1e9, 1e9, 0.0, 0.0)
			for k in range(9):
				var uu := float(k) / 8.0
				bb = bb.expand(Vector2(twig_cx(t, uu), twig_cy(t, uu)))
			t["bb"] = bb.grow(40.0)
			_twigs.append(t)

static func trunk_x(y: float) -> float:
	return float(TRUNK_X) + sin((float(BASE_Y) - y) / 90.0) * 6.0

## 主干半宽。⚠️ y=0 是**树顶**、y=BASE_Y 是**树根**。
const TRUNK_TIP_H := 400.0   ## 顶部收束的高度范围（用户定：最后 400 格）
const BRANCH_TIP_HALF := 18.0 ## 侧枝末端半宽 —— 主干顶就收到这个宽度，**不收成 0**

static func trunk_half(y: float) -> int:
	if y > float(BASE_Y):
		return 0
	var t := clampf(y / float(BASE_Y), 0.0, 1.0)
	var half := TRUNK_TOP_HALF + (TRUNK_BASE_HALF - TRUNK_TOP_HALF) * pow(t, 1.4)
	# 顶部收成**尖**：原来 y<20 直接归零，收束太突兀。
	# 现在在最后 TRUNK_TIP_H 格内用 pow 平滑收到 0，形成树梢。
	# 顶部收束：**收到侧枝末端宽度**，不收成 0（用户定）。
	# 收到 0 是一根针；收到枝末宽度，树顶才是一段粗壮的梢。
	if y < TRUNK_TIP_H:
		var kk := pow(clampf(y / TRUNK_TIP_H, 0.0, 1.0), 0.55)
		half = lerpf(BRANCH_TIP_HALF, half, kk)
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
## 小枝中心线：从大枝上某点出发，**朝外上方**生长，末端回收。
static func twig_cy(t: Dictionary, u: float) -> float:
	var b: Dictionary = _branches[int(t["b"])]
	var y0 := branch_cy(b, float(t["u0"]))
	var tl: float = float(t["len"])
	return y0 - tl * u * float(t["up"]) + tl * u * u * 0.55

static func twig_cx(t: Dictionary, u: float) -> float:
	var b: Dictionary = _branches[int(t["b"])]
	var dir: int = b["dir"]
	var ln: float = float(b["len"])
	var x0 := float(TRUNK_X) + float(dir) * float(t["u0"]) * ln
	var tl: float = float(t["len"])
	return x0 + float(dir) * float(t["side"]) * tl * 0.50 * u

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
		# **y 包围盒预筛**：一条枝只覆盖有限的 y 范围（枝长 10~25 屏但下垂有限）。
		# 没有这一层时，每个格子都要对 7 条枝算 sin 曲线 —— 实测只有 91k 像素/秒，
		# 全树 1:1 要 125 秒。绝大多数格子其实离这条枝很远，一行比较就能排除。
		if y < float(b["y0"]) or y > float(b["y1"]):
			continue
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
	# ---- 小枝（与大枝同样取并集，接口才连续）----
	for t in _twigs:
		var bb: Rect2 = t["bb"]
		if not bb.has_point(Vector2(x, y)):
			continue                    # 一行比较就排除，绝大多数格子走这里
		var tl: float = float(t["len"])
		# **分段最近距离**。
		# 原来的写法是用 y 反推参数 u（u ≈ 0.5 + (y-cy(0.5))/len），
		# 对小枝这种**斜着朝外上方**长的形状根本不成立 ——
		# 实测中心线上只有 2~11/11 个点能命中，特写图里什么都看不见。
		var pd := 1e9
		var pu := 0.0
		var ax := twig_cx(t, 0.0)
		var ay := twig_cy(t, 0.0)
		for k in range(1, 9):
			var uu := float(k) / 8.0
			var bx := twig_cx(t, uu)
			var by := twig_cy(t, uu)
			var ex := bx - ax
			var ey := by - ay
			var el := ex * ex + ey * ey
			var tt := 0.0
			if el > 0.0001:
				tt = clampf(((x - ax) * ex + (y - ay) * ey) / el, 0.0, 1.0)
			var qx := ax + ex * tt
			var qy := ay + ey * tt
			var dd := Vector2(x - qx, y - qy).length()
			if dd < pd:
				pd = dd
				pu = (float(k - 1) + tt) / 8.0
			ax = bx
			ay = by
		var th := maxf(4.0, tl * 0.06 * (1.0 - pu * 0.8))
		if pd <= th:
			best = maxf(best, (1.0 - pd / th) * 0.88)
	# ---- 结构优先 ----
	# 两条规则方向**相反**，各管一段，别搞混：
	#   主干 <-> 侧枝：两个圆柱**取并集**（谁浸得深谁出字符）
	#   叶   <-> 结构：**结构优先**（叶永远不覆盖结构）
	if best > 0.0:
		return RAMP[clampi(int(round(best * 21.0)), 0, RAMP.size() - 1)]
	if not leaves_enabled:
		return " "
	return _leaf_at(x, y)

## 叶：沿枝散布的**轻字符**层。
## 照搜到的做法（Growing an ASCII Forest: A Recursive Journey）：
##   a) 叶是轻字符稀疏散布，结构能透出来 —— 不是实心块
##   b) 密度从枝向外**衰减**；越靠枝外段，叶团越大越密
##   c) **结构优先**：这个方法只在结构为空的格子上被调用
static func _leaf_at(x: float, y: float) -> String:
	for b in _branches:
		var dir: int = b["dir"]
		var ln: float = float(b["len"])
		var s := (x - float(TRUNK_X)) * float(dir)
		if s < ln * 0.12 or s > ln * 1.30:
			continue
		var u := clampf(s / ln, 0.0, 1.0)
		var cy := branch_cy(b, u)
		var reach := 70.0 + 230.0 * u
		var d := absf(y - cy)
		if d > reach:
			continue
		# **两端收圆**：只在 s 范围内判定会得到硬边矩形（第一版就是这样，
		# 出来是一块块矩形噪点）。这里在两端各给一段衰减，叶团才是圆钝的。
		var t_end := clampf((u - 0.10) / 0.22, 0.0, 1.0) * clampf((1.32 - u) / 0.36, 0.0, 1.0)
		var dens := (1.0 - d / reach) * (0.30 + 0.70 * u) * t_end
		# **成团**：参考图里的叶是一簇簇的，不是均匀撒点。用低频噪声做团块。
		var clump := sin(x * 0.021 + y * 0.017) * 0.5 + sin(x * 0.043 - y * 0.031) * 0.5
		dens *= 0.50 + 0.50 * (clump * 0.5 + 0.5)
		if dens <= 0.0:
			continue
		var h := int(round(x * 0.7)) * 73856093 ^ int(round(y * 1.1)) * 19349663
		var r := float(absi(h) % 1000) / 1000.0
		if r > dens * 0.62:
			continue
		if r < dens * 0.09:
			return NEEDLE[0] if dir < 0 else NEEDLE[1]
		return RAMP[clampi(int(round(dens * 9.0)), 0, RAMP.size() - 1)]
	return " "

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
