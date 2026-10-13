class_name TreeSource
extends RefCounted
## 整棵树 —— **唯一的源**。**树就是地图。**
##
## 尺寸见 ⟨PHO/技术路线_v2.md⟩ 五点九/五点十一：
##   整棵树 5600 x 2040 格 = 67200 x 36720 px = **52 屏宽 x 51 屏高**
##   可玩的七张图加起来只占纵向 33.3%；每张可玩地图 = 它的一个**裁切窗口**
##
## **确定性**：没有随机数，同一个坐标永远同一个字符 —— 所以 1140 万格也能按需算。
## 只用**实测有字**的字符（tests/test_font.gd 的 ART_VOCAB）。
##
## ---------------------------------------------------------------------------
## **热路径（性能）** —— 这一版把 char_at 从 110us/格 降到个位数：
##   实测远景 content_row 单次 26ms（240 格）= 110us/格，远景 _process 因此
##   每帧要 200ms+，滑动时帧率掉到 3~9（用户实测 0.2~9 FPS）。
##   瓶颈不是我以为的 sin，而是**每格都在查字典 + 构造 Vector2**：
##     7 条大枝  每条一次 b["y0"]/b["dir"]/b["len"] 查字典 + branch_cy(含 sin) + branch_half(含 pow)
##     27 条小枝 每条一次 t["bb"] 查字典 + 构造 Vector2 + Rect2.has_point
##   改法：全部预计算进 **PackedFloat32Array**，热路径只按下标读、只做浮点比较与插值。
##     主干 -> 两张一维 LUT（中心 x、半宽），按 y 直读（消掉 pow 与 7 次腋部循环）
##     大枝 -> y 包围盒数组 + 中心线/半宽**采样**数组（线性插值，消掉 sin/pow）
##     小枝 -> 包围盒数组 + 中心线采样数组（包围盒预筛后只剩一两条要算 8 段距离）
##   字典结构保留给调试接口用，但**不在热路径上**。
## ---------------------------------------------------------------------------

const W := 5600
const H := 2040
const BASE_Y := H - 1
const TRUNK_X := W / 2

## 数学密度梯度：按着墨量从轻到重。明暗按**到表面的距离**算，不是撒的。
const RAMP := ["·", "•", "¤", "§", "¶", "†", "‡", "∈", "∋", "α", "β", "ε", "ν", "ρ", "σ", "∂", "Σ", "Φ", "Ψ", "Ω", "▓", "█"]
## 松针/叶脉用的定向笔触。
const NEEDLE := ["╱", "╲", "│"]

const TRUNK_BASE_HALF := 130.0
const TRUNK_TOP_HALF := 45.0
const FILLET_H := 52.0
const TRUNK_TIP_H := 400.0
const BRANCH_TIP_HALF := 18.0

## 主枝 7 条（用户定：14 太多，7 够）。**刻意不用等差数列**。
const BRANCH_SPECS := [
	{"len": 2675.0, "dy": 390.0, "dir": -1},
	{"len": 2050.0, "dy": 520.0, "dir": 1},
	{"len": 1720.0, "dy": 760.0, "dir": -1},
	{"len": 1180.0, "dy": 1010.0, "dir": 1},
	{"len": 1500.0, "dy": 1240.0, "dir": -1},
	{"len": 860.0, "dy": 1500.0, "dir": 1},
	{"len": 640.0, "dy": 1730.0, "dir": -1},
]
const LEN_MAX := 2675.0

## 取哪一部分。**远景只要叶、近景只要结构**（用户定）：
##   - 远景是"远处的树" -> 读的是树冠轮廓，枝干细节在远处没有意义，
##     而且会和近景重复画同一根树干。
##   - 近景是"脚下的树" -> 要结构（主干/大枝/小枝），叶留到精修时手工加。
## 见 ⟨PHOrpg/tools/ref/...⟩ 那份《字符画生成困难》的方向 1：
##   静态内容预渲染。远景树是**完全静态且确定性**的，所以它最终会被烘成贴图，
##   这个模式开关就是烘焙时用的。
enum Part { STRUCTURE, LEAVES, BOTH }
static var part: int = Part.STRUCTURE

## 兼容旧开关：false = 不出叶（等价于 Part.STRUCTURE）
static var leaves_enabled := false

## 每条枝中心线的采样段数（采样点数 = NSAMP + 1）。
const NSAMP := 32

# ---------------- 扁平热路径数据 ----------------
static var _ready_flag := false
static var _tx_lut := PackedFloat32Array()      ## 主干中心 x，下标 = y
static var _th_lut := PackedFloat32Array()      ## 主干半宽，下标 = y
static var _nb := 0
static var _b_y0 := PackedFloat32Array()
static var _b_y1 := PackedFloat32Array()
static var _b_dir := PackedFloat32Array()
static var _b_len := PackedFloat32Array()
static var _b_cy := PackedFloat32Array()        ## 中心线 y 采样，每条 NSAMP+1 个
static var _b_hw := PackedFloat32Array()        ## 半宽采样
static var _nt := 0
static var _t_x0 := PackedFloat32Array()
static var _t_x1 := PackedFloat32Array()
static var _t_y0 := PackedFloat32Array()
static var _t_y1 := PackedFloat32Array()
static var _t_cx := PackedFloat32Array()        ## 中心线 x 采样
static var _t_cy := PackedFloat32Array()        ## 中心线 y 采样
static var _t_hw := PackedFloat32Array()        ## 半宽采样

# ---------------- 调试/接口用的字典结构（不在热路径） ----------------
static var _branches: Array = []
static var _twigs: Array = []

# ===========================================================================
# 参考实现（慢，但语义清楚）—— 用来生成 LUT / 采样，以及给探针调用
# ===========================================================================

static func trunk_x(y: float) -> float:
	return float(TRUNK_X) + sin((float(BASE_Y) - y) / 90.0) * 6.0

## 主干半宽。⚠️ y=0 是**树顶**、y=BASE_Y 是**树根**，所以 t 直接就是 y/BASE_Y。
static func trunk_half(y: float) -> int:
	if y > float(BASE_Y):
		return 0
	var t := clampf(y / float(BASE_Y), 0.0, 1.0)
	var half := TRUNK_TOP_HALF + (TRUNK_BASE_HALF - TRUNK_TOP_HALF) * pow(t, 1.4)
	# 顶部收束：**收到侧枝末端宽度**，不收成 0（用户定）。
	if y < TRUNK_TIP_H:
		var kk := pow(clampf(y / TRUNK_TIP_H, 0.0, 1.0), 0.55)
		half = lerpf(BRANCH_TIP_HALF, half, kk)
	# 腋部：侧枝根部把主干向外鼓一点，衔接更自然
	for b in _branches:
		var d := absf(y - float(b["y"]))
		if d < FILLET_H:
			half += 4.0 * (1.0 - d / FILLET_H)
	if t > 0.97:
		half += (t - 0.97) * 900.0
	return maxi(1, int(round(half)))

## 大枝中心线。**弧度随长度缩放**：最长的保持 0.20，越短越平。
static func branch_cy(b: Dictionary, u: float) -> float:
	var ln: float = float(b["len"])
	var k := ln / LEN_MAX
	return float(b["y"]) - sin(u * PI * 0.85) * ln * 0.10 * k + u * u * ln * 0.20 * k

## 大枝半宽。**根部粗细随长度变化**。梢头约 18。
static func branch_half(b: Dictionary, u: float) -> int:
	var k := float(b["len"]) / LEN_MAX
	var root := lerpf(20.0, 78.0, k)
	return maxi(8, int(round(lerpf(root, 18.0, pow(u, 0.7)))))

## 小枝中心线：从大枝上某点出发，朝外上方生长，末端回收。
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

static func twig_half(t: Dictionary, u: float) -> float:
	var tl: float = float(t["len"])
	return maxf(4.0, tl * 0.06 * (1.0 - u * 0.8))

static func _ensure() -> void:
	if _ready_flag:
		return
	# 1) 大枝与位置（字典结构，供参考实现与调试）
	_branches.clear()
	for s in BRANCH_SPECS:
		_branches.append({
			"y": int(float(BASE_Y) - float(s["dy"])),
			"dir": int(s["dir"]),
			"len": int(s["len"]),
		})
	# 2) 小枝
	_twigs.clear()
	for bi in range(_branches.size()):
		var b: Dictionary = _branches[bi]
		var ln0: float = float(b["len"])
		var n := 3 + (bi % 3)
		for ti in range(n):
			var hh := (bi * 31 + ti * 17) * 7919
			_twigs.append({
				"b": bi,
				"u0": 0.30 + 0.62 * (float(hh % 100) / 100.0),
				"up": 0.55 + 0.85 * (float((hh / 7) % 100) / 100.0),
				"len": ln0 * (0.09 + 0.17 * (float((hh / 13) % 100) / 100.0)),
				"side": 1 if (hh % 2 == 0) else -1,
			})
	# 3) 主干 LUT（按 y 直读，消掉 pow 与 7 次腋部循环）
	_tx_lut.resize(H)
	_th_lut.resize(H)
	for y in range(H):
		_tx_lut[y] = trunk_x(float(y))
		_th_lut[y] = float(trunk_half(float(y)))
	# 4) 大枝扁平化
	_nb = _branches.size()
	var stride := NSAMP + 1
	_b_y0.resize(_nb)
	_b_y1.resize(_nb)
	_b_dir.resize(_nb)
	_b_len.resize(_nb)
	_b_cy.resize(_nb * stride)
	_b_hw.resize(_nb * stride)
	for i in range(_nb):
		var b: Dictionary = _branches[i]
		var ln: float = float(b["len"])
		var lo := 1.0e18
		var hi := -1.0e18
		for k in range(stride):
			var u := float(k) / float(NSAMP)
			var cy := branch_cy(b, u)
			var hw := float(branch_half(b, u))
			_b_cy[i * stride + k] = cy
			_b_hw[i * stride + k] = hw
			lo = minf(lo, cy - hw)
			hi = maxf(hi, cy + hw)
		_b_y0[i] = lo
		_b_y1[i] = hi
		_b_dir[i] = float(b["dir"])
		_b_len[i] = ln
	# 5) 小枝扁平化
	_nt = _twigs.size()
	_t_x0.resize(_nt)
	_t_x1.resize(_nt)
	_t_y0.resize(_nt)
	_t_y1.resize(_nt)
	_t_cx.resize(_nt * stride)
	_t_cy.resize(_nt * stride)
	_t_hw.resize(_nt * stride)
	for i in range(_nt):
		var t: Dictionary = _twigs[i]
		var x0 := 1.0e18
		var x1 := -1.0e18
		var y0 := 1.0e18
		var y1 := -1.0e18
		for k in range(stride):
			var u := float(k) / float(NSAMP)
			var cx := twig_cx(t, u)
			var cy := twig_cy(t, u)
			var hw := twig_half(t, u)
			_t_cx[i * stride + k] = cx
			_t_cy[i * stride + k] = cy
			_t_hw[i * stride + k] = hw
			x0 = minf(x0, cx - hw)
			x1 = maxf(x1, cx + hw)
			y0 = minf(y0, cy - hw)
			y1 = maxf(y1, cy + hw)
		_t_x0[i] = x0
		_t_x1[i] = x1
		_t_y0[i] = y0
		_t_y1[i] = y1
	_ready_flag = true

# ===========================================================================
# 热路径
# ===========================================================================

## 某个世界树坐标上画什么字符。空格 = 空。
static func char_at(x: float, y: float) -> String:
	if not _ready_flag:
		_ensure()
	if y < 0.0 or y >= float(H) or x < 0.0 or x >= float(W):
		return " "
	var best := 0.0
	# ---- 主干：LUT 直读 ----
	var iy := int(y)
	var half := _th_lut[iy]
	if half > 0.0:
		var off := absf(x - _tx_lut[iy])
		if off <= half:
			best = 1.0 - off / half
	# ---- 大枝：包围盒 + 采样插值（无字典、无 sin/pow）----
	var stride := NSAMP + 1
	for i in range(_nb):
		if y < _b_y0[i] or y > _b_y1[i]:
			continue
		var dir := _b_dir[i]
		var ln := _b_len[i]
		var s := (x - float(TRUNK_X)) * dir
		if s < 0.0 or s > ln:
			continue
		var f := s / ln * float(NSAMP)
		var k := int(f)
		if k >= NSAMP:
			k = NSAMP - 1
		var fr := f - float(k)
		var bi_l := i * stride + k
		var cy := _b_cy[bi_l] * (1.0 - fr) + _b_cy[bi_l + 1] * fr
		var hb := _b_hw[bi_l] * (1.0 - fr) + _b_hw[bi_l + 1] * fr
		var dy := absf(y - cy)
		if dy <= hb:
			var e2 := dy / hb
			best = maxf(best, (1.0 - e2 * e2) * 0.93)
	# ---- 小枝：包围盒预筛（一格四比较即排除绝大多数），过关的做分段最近距离 ----
	for i in range(_nt):
		if x < _t_x0[i] or x > _t_x1[i] or y < _t_y0[i] or y > _t_y1[i]:
			continue
		var bj := i * stride
		var pd := 1.0e18
		var pu := 0.0
		for k in range(NSAMP):
			var ax := _t_cx[bj + k]
			var ay := _t_cy[bj + k]
			var bx := _t_cx[bj + k + 1]
			var by := _t_cy[bj + k + 1]
			var ex := bx - ax
			var ey := by - ay
			var el := ex * ex + ey * ey
			var tt := 0.0
			if el > 0.0001:
				tt = ((x - ax) * ex + (y - ay) * ey) / el
				tt = clampf(tt, 0.0, 1.0)
			var qx := ax + ex * tt
			var qy := ay + ey * tt
			var dx2 := x - qx
			var dy2 := y - qy
			var dd := dx2 * dx2 + dy2 * dy2
			if dd < pd:
				pd = dd
				pu = (float(k) + tt) / float(NSAMP)
		var thr := _t_hw[bj + int(pu * float(NSAMP))]
		if pd <= thr * thr:
			var d2 := sqrt(pd)
			best = maxf(best, (1.0 - d2 / thr) * 0.88)
	# ---- 结构优先 ----
	# 两条规则方向**相反**，各管一段，别搞混：
	#   主干 <-> 侧枝：两个近似圆柱**取并集**（谁浸得深谁出字符）
	#   叶   <-> 结构：**结构优先**（叶永远不覆盖结构）
	# ---- 按模式取舍 ----
	# 结构（主干/大枝/小枝）与叶分开取：远景只要叶、近景只要结构。
	var leaf := ""
	if part != Part.STRUCTURE:
		leaf = _leaf_at(x, y)
	if part == Part.LEAVES:
		return leaf                      # 远景：只出叶，结构全部丢掉
	if best > 0.0:
		return RAMP[clampi(int(round(best * 21.0)), 0, RAMP.size() - 1)]
	if part == Part.BOTH and leaf != "":
		return leaf
	if leaves_enabled and leaf != "":
		return leaf
	return " "

## 叶：沿枝散布的**轻字符**层。
## 照搜到的做法（Growing an ASCII Forest）：
##   a) 叶是轻字符稀疏散布，结构能透出来 —— 不是实心块
##   b) 密度从枝向外**衰减**；越靠枝外段，叶团越大越密
##   c) **结构优先**：这个方法只在结构为空的格子上被调用
##   d) 两端收圆 + 低频噪声成团（第一版是硬边矩形噪点，已修）
static func _leaf_at(x: float, y: float) -> String:
	for i in range(_nb):
		if y < _b_y0[i] or y > _b_y1[i]:
			continue
		var dir := _b_dir[i]
		var ln := _b_len[i]
		var s := (x - float(TRUNK_X)) * dir
		if s < ln * 0.12 or s > ln * 1.30:
			continue
		var u := clampf(s / ln, 0.0, 1.0)
		var f := u * float(NSAMP)
		var k := int(f)
		if k >= NSAMP:
			k = NSAMP - 1
		var fr := f - float(k)
		var bl := i * (NSAMP + 1) + k
		var cy := _b_cy[bl] * (1.0 - fr) + _b_cy[bl + 1] * fr
		var reach := 70.0 + 230.0 * u
		var d := absf(y - cy)
		if d > reach:
			continue
		var t_end := clampf((u - 0.10) / 0.22, 0.0, 1.0) * clampf((1.32 - u) / 0.36, 0.0, 1.0)
		var dens := (1.0 - d / reach) * (0.30 + 0.70 * u) * t_end
		var clump := sin(x * 0.021 + y * 0.017) * 0.5 + sin(x * 0.043 - y * 0.031) * 0.5
		dens *= 0.50 + 0.50 * (clump * 0.5 + 0.5)
		if dens <= 0.0:
			continue
		var h := int(round(x * 0.7)) * 73856093 ^ int(round(y * 1.1)) * 19349663
		var r := float(absi(h) % 1000) / 1000.0
		if r > dens * 0.62:
			continue
		if r < dens * 0.09:
			return NEEDLE[0] if dir < 0.0 else NEEDLE[1]
		return RAMP[clampi(int(round(dens * 9.0)), 0, RAMP.size() - 1)]
	return " "

# ===========================================================================
# 可玩地图在树上的纵向窗口（单位：树格），**算出来**不写死。
# ===========================================================================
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
