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
	# 6) 叶团（离散球）+ 桶索引
	_build_leaves()
	_ready_flag = true

# ===========================================================================
# 热路径
# ===========================================================================

## 某个世界树坐标上画什么字符。空格 = 空。
## 某个世界树坐标上画什么字符。空 = " "。
## **永远返回单个字符，空必须是 " "** —— 返回 "" 会让远景的列错位。
static func char_at(x: float, y: float) -> String:
	if not _ready_flag:
		_ensure()
	if y < 0.0 or y >= float(H) or x < 0.0 or x >= float(W):
		return " "
	var best := _struct_ink(x, y)
	var leaf := " "
	if part != Part.STRUCTURE:
		leaf = _leaf_at(x, y)
	if part == Part.LEAVES:
		return leaf
	if best > 0.0:
		# 内部：先看树皮长条（沿枝干方向的沟槽），其余按调色板填充（单调墨量）
		var bark := _bark_at(x, y, best)
		if bark != "":
			return bark
		return ArtPalette.fill_for(best, x, y)
	if leaf != " ":
		return leaf
	return " "


## 「谁浸得深谁出字符」——主干与大枝按各自**浸入深度**取并集。
## **轮廓（_struct_ink）与纹理（_bark_at）共用这一个判定**：
## 之前纹理写的是「在不在主干里，是就用主干」，于是侧枝的纹路在主干边缘被硬切断，
## 看起来就是"直接拼上去"。现在纹路也按同一个并集走，侧枝纹理会**伸进主干**，
## 两个近似圆柱互相镶嵌的样子才在纹理上也成立。
## 返回 {ink, id, along, across, radius}；不在主干/大枝内时返回空字典。
## id: 0 = 主干，i+1 = 第 i 条大枝。along/across = 该特征自身的纵向/横向坐标。
static func _feature_at(x: float, y: float) -> Dictionary:
	var out := {}
	var sec := 0.0
	var iy := int(y)
	if iy >= 0 and iy < H:
		var half := _th_lut[iy]
		if half > 0.0:
			var off := absf(x - _tx_lut[iy])
			if off <= half:
				out = {"ink": 1.0 - off / half, "id": 0, "along": y, "across": off, "radius": half}
	var stride := NSAMP + 1
	for i in range(_nb):
		if y < _b_y0[i] or y > _b_y1[i]:
			continue
		var dir := _b_dir[i]
		var ln := _b_len[i]
		var sc := (x - float(TRUNK_X)) * dir
		if sc < 0.0 or sc > ln:
			continue
		var f := sc / ln * float(NSAMP)
		var k := clampi(int(f), 0, NSAMP - 1)
		var fr := f - float(k)
		var bl := i * stride + k
		var cy := _b_cy[bl] * (1.0 - fr) + _b_cy[bl + 1] * fr
		var hb := _b_hw[bl] * (1.0 - fr) + _b_hw[bl + 1] * fr
		var dy := absf(y - cy)
		if dy > hb:
			continue
		var e2 := dy / hb
		var ink := (1.0 - e2 * e2) * 0.93
		# 纹理的"横向"要按**垂直于枝轴**算：陡枝（b5/b6 斜率 >1）用竖向距离会算错条宽。
		# 注意：上面那两条形状判定**不动**（轮廓已定稿）。
		var k0 := maxi(0, k - 1)
		var k1 := mini(NSAMP, k + 1)
		var vx := (float(k1) - float(k0)) / float(NSAMP) * ln * dir
		var vy := _b_cy[i * stride + k1] - _b_cy[i * stride + k0]
		var vl := sqrt(vx * vx + vy * vy)
		var across := dy
		if vl > 0.0001:
			across = absf((y - cy) * (vx / vl) - (sc - (float(k) + fr) / float(NSAMP) * ln) * (vy / vl))
		var top := float(out.get("ink", -1.0))
		if ink > top:
			sec = maxf(sec, top)
			out = {"ink": ink, "id": i + 1, "along": sc, "across": across, "radius": hb}
		else:
			sec = maxf(sec, ink)
	# 注意：**没命中任何特征时不要塞 sec**，否则 _bark_at 里的 is_empty()/has() 判不出来
	if not out.is_empty():
		out["sec"] = sec
	return out

## 供测试/工具用的公开入口（内部实现是私有的 _feature_at / _struct_ink，
## 跨脚本静态解析私有名会失败，所以这里包一层）。
static func ink_at(x: float, y: float) -> float:
	return _struct_ink(x, y)

static func joint_at(x: float, y: float) -> Dictionary:
	return _feature_at(x, y)

## 结构场墨量 0..1，与 part 无关（叶也靠它找枝）。
## 主干 <-> 侧枝 = 两个近似圆柱**取并集**：谁浸得深谁出字符。
static func _struct_ink(x: float, y: float) -> float:
	var best := float(_feature_at(x, y).get("ink", 0.0))
	var stride := NSAMP + 1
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
	return best


## 树皮纹理：填充区里沿**枝干方向**的长条沟槽。
## 条宽 3~6 格、段长 27~54 格（0.25~0.5 屏），**段内符号不变** —— 不变才读成一条沟槽；
## 只铺一部分条（约 62%），全铺就成网格而不是树皮了。
## 主干取「沿 = y / 横 = 离中心」，大枝取「沿 = 沿枝参数 / 横 = 离中心线」，
## 所以纹理天然顺着枝干走。

## 所有可能被画出来的字符（烘图工具建字模表用）——从调色板取，别另抄一份。
static func palette_chars() -> Array:
	var out: Array = [" "]
	for tbl in [ArtPalette.FILL, ArtPalette.LEAF, ArtPalette.BARK, ArtPalette.LINE]:
		for e in tbl:
			var c := String(e[0])
			if not out.has(c):
				out.append(c)
	for c in NEEDLE:
		if not out.has(c):
			out.append(c)
	return out

static func _bark_at(x: float, y: float, best: float) -> String:
	if best < ArtPalette.BARK_DEPTH:
		return ""
	var ft := _feature_at(x, y)
	if not ft.has("along"):
		return ""
	# **焊接带**：主干与侧枝浸入深度接近的地方就是两个圆柱相交的焊缝。
	# 那里纹理要**褪掉**（画平滑填充），否则两套纹理在此硬接 —— 就是"侧枝直接拼上去"的观感。
	if best - float(ft.get("sec", 0.0)) < ArtPalette.BARK_WELD:
		# 焊缝：不画长条，但按密度撒**伪随机字符**（1/BARK_WELD_DENSITY），
		# 让交界处有个过渡，而不是干净到像被切断。
		var cxi := int(round(x))
		var cyi := int(round(y))
		# 先按格子混合一次，再混种子：直接 cxi*a+cyi*b 沿直线走会相关，密度会偏低。
		var cell := _lh2(cxi, cyi)
		if _lh2(cell + ArtPalette.BARK_SEED, 5) % ArtPalette.BARK_WELD_DENSITY == 0:
			return String(ArtPalette.BARK[_lh2(cell * 31 + cyi, 13) % ArtPalette.BARK.size()][0])
		return ""
	var along := float(ft["along"])
	var across := float(ft["across"])
	var fid := int(ft["id"])
	if float(ft["radius"]) <= 0.0:
		return ""
	# 周期决定块的位置/疏密；条只占周期的一部分（粗细 = 周期 × BARK_WID_RATIO）。
	# 直接把"宽度"调小会让**条数翻倍**（面积不变、观感变成密密麻麻的细虚线），所以拆开。
	var pspan := ArtPalette.BARK_PITCH_MAX - ArtPalette.BARK_PITCH_MIN + 1
	var pitch := float(ArtPalette.BARK_PITCH_MIN + _lh2(fid, 3) % pspan)
	var wid := maxf(1.0, pitch * ArtPalette.BARK_WID_RATIO)
	var si := int(floor(across / pitch))
	if across - float(si) * pitch >= wid:
		return ""
	var key := fid * 977 + si
	# 稀疏度**按段**决定（用户口径：「一条上面的一段算一块」）：
	# 一段 = 沿枝干方向 27~53 格的一整块；保留 1/3 的段，其余整段还原成原填充。
	# 段内符号不变（所以一段就是一条短沟槽），伪随机种子 ArtPalette.BARK_SEED 可改。
	var segs := ArtPalette.BARK_SEG_MAX - ArtPalette.BARK_SEG_MIN + 1
	var seglen := float(ArtPalette.BARK_SEG_MIN + _lh2(key, 7) % segs)
	var phase := float(_lh2(key, 11) % 1009)
	var seg := int(floor((along + phase) / seglen))
	if _lh2(ArtPalette.BARK_SEED + key * 131 + seg, 5) % ArtPalette.BARK_KEEP != 0:
		return ""
	return String(ArtPalette.BARK[_lh2(key * 31 + seg, 13) % ArtPalette.BARK.size()][0])

## 叶：**裹着枝的叶团** —— 不是沿枝的密度带，也不是稀疏点阵。
## 硬指标：把结构全丢掉、只画叶，图上仍然要读得出是一棵树。
## 所以叶必须包住整棵树的骨架，一团一团的挂上去：
##   a) 主干：每 32 格一团，半径 = 主干半宽 × 1.35 + 噪声 → 给出纵轴
##   b) 大枝：沿中心线每 ~30 格一团，半径 = 枝半宽 × 1.55 + 噪声 → 枝弧可见
##   c) 小枝：每枝 4 团，小半径
##   d) 越靠枝外段越大越密 → 树冠比树干胖
## 结构优先：char_at 只在结构为空时才用叶。空返回 " "。
const LEAF_BUCKET := 64.0
static var _leaf_n := 0
static var _leaf_cx := PackedFloat32Array()
static var _leaf_cy := PackedFloat32Array()
static var _leaf_r := PackedFloat32Array()
static var _leaf_d := PackedFloat32Array()
static var _leaf_nx := PackedFloat32Array()
static var _lb_cols := 0
static var _lb_rows := 0
static var _lb_start := PackedInt32Array()
static var _lb_items := PackedInt32Array()

static func _lh2(a: int, b: int) -> int:
	var h := a * 374761393 + b * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return absi(h)

static func _lh01(a: int, b: int) -> float:
	return float(_lh2(a, b) % 10007) / 10007.0

static func _add_leaf(cx: float, cy: float, rr: float, dd: float, nx: float) -> void:
	_leaf_cx.append(cx)
	_leaf_cy.append(cy)
	_leaf_r.append(rr)
	_leaf_d.append(dd)
	_leaf_nx.append(nx)

static func _build_leaves() -> void:
	_leaf_cx = PackedFloat32Array()
	_leaf_cy = PackedFloat32Array()
	_leaf_r = PackedFloat32Array()
	_leaf_d = PackedFloat32Array()
	_leaf_nx = PackedFloat32Array()
	var stride := NSAMP + 1
	var tx := float(TRUNK_X)
	# a) 主干：纵轴
	var y := 0.0
	while y < float(H):
		var iy := clampi(int(y), 0, H - 1)
		var hw := _th_lut[iy]
		if hw > 0.0:
			var hv := _lh01(iy, 11)
			var rr := hw * 1.35 + 12.0 + 18.0 * hv
			var dx := (_lh01(iy, 13) - 0.5) * rr * 0.5
			_add_leaf(_tx_lut[iy] + dx, y, rr, 0.55 + 0.25 * hv, 1.0 if dx >= 0.0 else -1.0)
		y += 32.0
	# b) 大枝：枝弧
	for i in range(_nb):
		var ln := _b_len[i]
		var dir := _b_dir[i]
		var step := maxf(30.0, ln / 58.0)
		var s := 0.0
		while s <= ln:
			var u := s / ln
			var f := u * float(NSAMP)
			var k := clampi(int(f), 0, NSAMP - 1)
			var fr := f - float(k)
			var bl := i * stride + k
			var cy := _b_cy[bl] * (1.0 - fr) + _b_cy[bl + 1] * fr
			var hb := _b_hw[bl] * (1.0 - fr) + _b_hw[bl + 1] * fr
			var hv2 := _lh01(i * 977 + int(s), 3)
			var rr2 := hb * 1.55 + 20.0 + 26.0 * hv2
			var dd2 := minf(1.0, 0.50 + 0.22 * hv2 + 0.22 * u)
			_add_leaf(tx + dir * s + (_lh01(i, int(s) + 5) - 0.5) * rr2 * 0.35,
				cy + (_lh01(i + 3, int(s)) - 0.5) * rr2 * 0.55, rr2, dd2, dir)
			s += step
	# c) 小枝
	for i in range(_nt):
		for j in range(4):
			var u3 := 0.12 + 0.29 * float(j)
			var f3 := u3 * float(NSAMP)
			var k3 := clampi(int(f3), 0, NSAMP - 1)
			var fr3 := f3 - float(k3)
			var bj := i * stride + k3
			var cx3 := _t_cx[bj] * (1.0 - fr3) + _t_cx[bj + 1] * fr3
			var cy3 := _t_cy[bj] * (1.0 - fr3) + _t_cy[bj + 1] * fr3
			var hw3 := _t_hw[bj] * (1.0 - fr3) + _t_hw[bj + 1] * fr3
			var hv3 := _lh01(i * 31 + j, 17)
			var rr3 := hw3 * 1.6 + 14.0 + 12.0 * hv3
			_add_leaf(cx3, cy3, rr3, 0.42 + 0.25 * hv3, 1.0 if cx3 >= tx else -1.0)
	_leaf_n = _leaf_cx.size()
	# 桶索引：远景逐格调用，必须只碰附近的叶团
	_lb_cols = int(float(W) / LEAF_BUCKET) + 1
	_lb_rows = int(float(H) / LEAF_BUCKET) + 1
	var nbk := _lb_cols * _lb_rows
	var cnt := PackedInt32Array()
	cnt.resize(nbk + 1)
	for i in range(_leaf_n):
		var ra := _leaf_r[i]
		var c0 := clampi(int((_leaf_cx[i] - ra) / LEAF_BUCKET), 0, _lb_cols - 1)
		var c1 := clampi(int((_leaf_cx[i] + ra) / LEAF_BUCKET), 0, _lb_cols - 1)
		var r0 := clampi(int((_leaf_cy[i] - ra) / LEAF_BUCKET), 0, _lb_rows - 1)
		var r1 := clampi(int((_leaf_cy[i] + ra) / LEAF_BUCKET), 0, _lb_rows - 1)
		for br0 in range(r0, r1 + 1):
			for bc0 in range(c0, c1 + 1):
				cnt[br0 * _lb_cols + bc0 + 1] += 1
	for si in range(nbk):
		cnt[si + 1] += cnt[si]
	_lb_start = cnt
	_lb_items.resize(cnt[nbk])
	var cur := PackedInt32Array()
	cur.resize(nbk)
	for i in range(_leaf_n):
		var rb := _leaf_r[i]
		var c0b := clampi(int((_leaf_cx[i] - rb) / LEAF_BUCKET), 0, _lb_cols - 1)
		var c1b := clampi(int((_leaf_cx[i] + rb) / LEAF_BUCKET), 0, _lb_cols - 1)
		var r0b := clampi(int((_leaf_cy[i] - rb) / LEAF_BUCKET), 0, _lb_rows - 1)
		var r1b := clampi(int((_leaf_cy[i] + rb) / LEAF_BUCKET), 0, _lb_rows - 1)
		for br1 in range(r0b, r1b + 1):
			for bc1 in range(c0b, c1b + 1):
				var sk := br1 * _lb_cols + bc1
				_lb_items[_lb_start[sk] + cur[sk]] = i
				cur[sk] += 1

static func _leaf_at(x: float, y: float) -> String:
	if _leaf_n == 0:
		return " "
	var bc := int(x / LEAF_BUCKET)
	var br := int(y / LEAF_BUCKET)
	if bc < 0 or bc >= _lb_cols or br < 0 or br >= _lb_rows:
		return " "
	var s := br * _lb_cols + bc
	var a := _lb_start[s]
	var e := _lb_start[s + 1]
	var best := 0.0
	var ndir := 1.0
	for k in range(a, e):
		var i := _lb_items[k]
		var rr := _leaf_r[i]
		var dx := x - _leaf_cx[i]
		if dx < -rr or dx > rr:
			continue
		var dy := y - _leaf_cy[i]
		if dy < -rr or dy > rr:
			continue
		var dd := dx * dx + dy * dy
		if dd > rr * rr:
			continue
		var q := 1.0 - sqrt(dd) / rr
		var dens := _leaf_d[i] * q * q
		if dens > best:
			best = dens
			ndir = _leaf_nx[i]
	if best <= 0.0:
		return " "
	var rv := float(_lh2(int(round(x)), int(round(y)) * 3 + 1) % 1024) / 1024.0
	if rv > best:
		return " "
	if rv < best * 0.22:
		return NEEDLE[0] if ndir < 0.0 else NEEDLE[1]
	return ArtPalette.leaf_for(best)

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

# ===========================================================================
# 地图截取区（**唯一真源**）：每张图在世界树上是哪一块。
# 三个用处共用这一张表：Scenery 的窗口、参考渲染的框、施工图。
# ===========================================================================
## 一屏（格）。地图可玩区之外必须多给一屏 —— 摄像机拍得到。
const SCREEN_COLS := 107
const SCREEN_ROWS := 40

## 地图工程尺寸（格）。来源 ⟨PHO/地图设计_第0关.md⟩ 三、地图总表（px / 12 与 / 18）。
const MAP_ENG := {
	"lv0_root": Vector2i(200, 40),
	"lv0_trunk_low": Vector2i(60, 80),
	"lv0_lower": Vector2i(75, 120),
	"lv0_trunk_mid": Vector2i(60, 100),
	"lv0_mid": Vector2i(75, 140),
	"lv0_trunk_high": Vector2i(60, 120),
	"lv0_upper": Vector2i(133, 80),
	"lv0_twig_matrix": Vector2i(117, 40),
	"lv0_twig_grad": Vector2i(117, 40),
	"lv0_twig_epsdelta": Vector2i(117, 40),
	"lv0_twig_contour": Vector2i(117, 40),
	"lv0_branch_matrix": Vector2i(75, 40),
	"lv0_branch_grad": Vector2i(75, 40),
	"lv0_branch_epsdelta": Vector2i(75, 40),
	"lv0_branch_contour": Vector2i(75, 40),
}

## 侧枝四张图挂哪条大枝（BRANCH_SPECS 下标）。设计依据 ⟨地图设计_第0关.md⟩ 四五节：
##   树干段·下(左侧门) -> b0 左 ; 低层(右侧门) -> b1 右 ; 中层(左侧门) -> b4 左 ; 树干段·上(右侧门) -> b5 右
const SIDE_BRANCH := {
	"lv0_twig_matrix": 0, "lv0_branch_matrix": 0,
	"lv0_twig_epsdelta": 4, "lv0_branch_epsdelta": 4,
	"lv0_twig_grad": 1, "lv0_branch_grad": 1,
	"lv0_twig_contour": 5, "lv0_branch_contour": 5,
}
## 树枝段锚在枝的 0.86 处（紧贴房间内侧），侧枝房间锚在枝末端 1.0。
const TWIG_U := 0.86

## 按游玩顺序排列（侧枝图紧跟它的父图）。施工图与总表都按这个序编号。
const PLAN_ORDER := [
	"lv0_root", "lv0_trunk_low", "lv0_twig_matrix", "lv0_branch_matrix",
	"lv0_lower", "lv0_twig_epsdelta", "lv0_branch_epsdelta",
	"lv0_trunk_mid", "lv0_mid", "lv0_twig_grad", "lv0_branch_grad",
	"lv0_trunk_high", "lv0_twig_contour", "lv0_branch_contour", "lv0_upper",
]

## 每张图的**中心点**（树格）。用户 2026-10 在施工图上逐张画箭头定的 —— 箭头尖端 = 中心。
## 这是排版真源：window_for 以它为中心摆贴图区，工程区再居中嵌在里面。
static var MAP_CENTER := {
	"lv0_root": Vector2(2664, 2019),
	"lv0_trunk_low": Vector2(2722, 1672),
	"lv0_twig_matrix": Vector2(1729, 1454),
	"lv0_branch_matrix": Vector2(1173, 1535),
	"lv0_lower": Vector2(2878, 1449),
	"lv0_twig_epsdelta": Vector2(2215, 706),
	"lv0_branch_epsdelta": Vector2(1758, 760),
	"lv0_trunk_mid": Vector2(2880, 1188),
	"lv0_mid": Vector2(2746, 799),
	"lv0_twig_grad": Vector2(3713, 1402),
	"lv0_branch_grad": Vector2(4423, 1556),
	"lv0_trunk_high": Vector2(2829, 525),
	"lv0_twig_contour": Vector2(3227, 490),
	"lv0_branch_contour": Vector2(3478, 519),
	"lv0_upper": Vector2(2736, 269),
}

## 一张图的截取窗口（树格）。**以 MAP_CENTER 为中心**；没有登记中心的才退回旧算法。
static func window_for(map_id: String, cols: int, rows: int) -> Rect2:
	if not _ready_flag:
		_ensure()
	if MAP_CENTER.has(map_id):
		var c: Vector2 = MAP_CENTER[map_id]
		return Rect2(c.x - float(cols) * 0.5, c.y - float(rows) * 0.5, float(cols), float(rows))
	var bs := bands()
	if bs.has(map_id):
		var b: Vector2 = bs[map_id]
		# **对称外扩**：多出来的行上下各分一半。对齐到底边会让外扩全跑到上面去。
		return Rect2(float(TRUNK_X) - float(cols) * 0.5,
			b.x - (float(rows) - b.y) * 0.5, float(cols), float(rows))
	if SIDE_BRANCH.has(map_id):
		var bi: int = SIDE_BRANCH[map_id]
		var u: float = TWIG_U if map_id.begins_with("lv0_twig_") else 1.0
		var f := u * float(NSAMP)
		var k := clampi(int(f), 0, NSAMP - 1)
		var fr := f - float(k)
		var bl := bi * (NSAMP + 1) + k
		var cy := _b_cy[bl] * (1.0 - fr) + _b_cy[bl + 1] * fr
		var cx := float(TRUNK_X) + _b_dir[bi] * (u * _b_len[bi])
		return Rect2(cx - float(cols) * 0.5, cy - float(rows) * 0.5, float(cols), float(rows))
	return Rect2(0.0, 0.0, float(cols), float(rows))

## 施工图数据：每张图的 {n, id, kind, eng, sprite}，n 就是图上标的号。
static func plan() -> Array:
	var out: Array = []
	for i in range(PLAN_ORDER.size()):
		var id: String = PLAN_ORDER[i]
		var e: Vector2i = MAP_ENG[id]
		var spx := e.x + SCREEN_COLS
		var spy := e.y + SCREEN_ROWS
		var spr := window_for(id, spx, spy)
		out.append({
			"n": i + 1,
			"id": id,
			"kind": kind_of(id),
			"eng": Rect2(spr.position.x + float(SCREEN_COLS) * 0.5,
				spr.position.y + float(SCREEN_ROWS) * 0.5, float(e.x), float(e.y)),
			"sprite": spr,
		})
	return out

static func kind_of(map_id: String) -> String:
	if map_id.begins_with("lv0_trunk_"):
		return "树干段"
	if map_id.begins_with("lv0_twig_"):
		return "树枝段"
	if map_id.begins_with("lv0_branch_"):
		return "侧枝房间"
	return "区域"
# 公开探针 ink_at / joint_at 供测试用
