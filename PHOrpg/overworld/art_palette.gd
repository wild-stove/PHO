class_name ArtPalette
extends RefCounted
## 字符画**调色板**（唯一真源）：每档按**实测墨量单调排列**，表里的数就是量的数。
##
## 为什么必须单调：旧 RAMP 里 20 个数学符号墨量全在 0.02~0.16（几乎一条平线），
## 只有最后两个是 ▓ 0.40 / █ 1.00 —— 于是「越实」不等于「越亮」，
## 树干内部（结构墨量 0.6~0.95）实际被画成 Σ/Φ/Ψ/Ω（墨量 0.06~0.09），看起来就是暗的。
## 现在每档附实测值，由 ⟨tests/test_palette.gd⟩ 钉住（缺字/单调/区间/长度）。
##
## ink = 字形栅格化灰度墨量 / 字号²（⟨tools/make_palette.gd⟩ 现测，字号 16）。
## **不要换字体**（缺字风险）：亮度和纹理一律靠改这里的用字解决。

const FONT_PATH := "res://fonts/NotoSansSC-VF.ttf"

## 填充/结构：树干·大枝实心区。1.000 -> 0.022，严格递减。
## **墨量间隔要均匀**：旧版在 ▋0.625 -> ◆0.477 之间有 0.15 的跳变，
## 于是"两个圆柱并集"的墨量梯度会在交界处量化成一条硬边 —— 侧枝看起来就是"拼上去的"。
## 现在每档间隔 <= 0.125，接缝处的密度过渡看不出台阶。
const FILL := [
	["█", 1.000], ["▉", 0.875], ["▊", 0.750], ["▋", 0.625], ["▌", 0.500], ["▓", 0.398],
	["◉", 0.359], ["▎", 0.250], ["▒", 0.199], ["¶", 0.164], ["░", 0.099], ["·", 0.022],
]

## 叶：树冠/远景的稀疏层。比填充轻，但仍单调；留数学符号当叶形。
const LEAF := [
	["▒", 0.199], ["¶", 0.164], ["∉", 0.117], ["░", 0.099], ["Φ", 0.092], ["∈", 0.091],
	["β", 0.089], ["∃", 0.086], ["α", 0.065], ["ρ", 0.063], ["Σ", 0.060], ["¤", 0.052],
	["ε", 0.048], ["†", 0.044], ["ν", 0.039], ["·", 0.022], ["•", 0.022],
]

## 树皮纹理：填充区里沿**枝干方向**的长条沟槽，用数学/物理符号。
## **必须与 FILL 不重叠**：重叠了就没法判定"这一格是填充还是树皮"（测试与工具都要这个区分）。
## 它们比填充轻一个量级，所以在实心块里读成「浅色沟槽」而不是噪点。
const BARK := [
	["Φ", 0.092], ["∈", 0.091], ["∋", 0.091], ["β", 0.089], ["∞", 0.083],
	["Ω", 0.082], ["≡", 0.080], ["≠", 0.078], ["∇", 0.075], ["§", 0.074], ["√", 0.073],
	["∂", 0.070], ["Ψ", 0.069], ["α", 0.065], ["ρ", 0.063], ["≈", 0.062], ["σ", 0.060],
	["Σ", 0.060], ["‡", 0.057], ["∮", 0.056], ["¤", 0.052], ["ε", 0.048], ["†", 0.044],
	["ν", 0.039], ["∫", 0.036],
]

## 细线：轮廓/框/针叶。只能当线，不能当填充（实测都 < 0.10）。
const LINE := ["─", "│", "┌", "┐", "└", "┘", "├", "┤", "┬", "┴", "┼", "╔", "╗", "╚", "╝",
	"║", "═", "╠", "╣", "╦", "╩", "╬", "╱", "╲"]

## 树皮长条：长度 0.25~0.5 屏（一屏 107 格 -> 27~53），宽度 3~6 格；
## **段内符号不变**才读成一条沟槽，段长太短就成噪点了。
const BARK_SEG_MIN := 27
const BARK_SEG_MAX := 53
## 纹理条的**周期**（格）：决定块的疏密与位置（每个特征各取一个周期）。
const BARK_PITCH_MIN := 2
const BARK_PITCH_MAX := 5
## 粗细 = 周期 × 这个比例（0.5 = 粗细是周期的一半，周期内另一半是填充）。
## 想让纹理更细就调小它，块的位置不动。
const BARK_WID_RATIO := 0.5
## 焊缝宽度：两个圆柱浸入深度差小于它的地方不画纹理（画平滑填充）。
## 没有它，两套纹理会在交界处硬接。
## 焊缝阈值：两个圆柱浸入深度差小于它就算焊缝。
## 实测（tools/probe_weld_width.gd）：0.12->92 格、0.04->38、0.03->29、0.02->18，
## 取 0.03 ≈ 原来的三分之一宽（宽度与阈值非线性，含 0.07 的几何偏移）。
const BARK_WELD := 0.03
## 树皮纹理的**伪随机种子**（可改）：决定"哪些纹理块保留、哪些整块还原成填充"。
## 想换一套分布就改这个数，测试里的覆盖率区间仍然成立。
const BARK_SEED := 20261013
## 保留比例：三分之一的**纹理块**保留，其余整块改回原填充。
## 块的口径 = **一条上的一段**（沿枝干方向 27~53 格），不是整条。
const BARK_KEEP := 3
## 焊缝密度：焊缝里**不画长条**，但撒 1/3 的伪随机字符（过渡感，密度 = 1/这个数）。
const BARK_WELD_DENSITY := 3
## 只在这层深度以内画条：更浅处留给轮廓的墨量梯度。
const BARK_DEPTH := 0.45

## 填充：best（结构墨量 0~1）越大越实，带 ±1 档抖动。
static func fill_for(best: float, x: float, y: float) -> String:
	return _pick(FILL, best, x, y)

## 叶：dens（叶密度 0~1）越大越实。
static func leaf_for(dens: float) -> String:
	var n := LEAF.size()
	var i := clampi(int(round((1.0 - dens) * float(n - 1))), 0, n - 1)
	return String(LEAF[i][0])

static func _pick(tbl: Array, v: float, x: float, y: float) -> String:
	var n := tbl.size()
	var base := clampi(int(round((1.0 - clampf(v, 0.0, 1.0)) * float(n - 1))), 0, n - 1)
	var j := _h2(int(round(x)), int(round(y))) % 2
	return String(tbl[clampi(base + j, 0, n - 1)][0])

static func _h2(a: int, b: int) -> int:
	var h := a * 374761393 + b * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

# ---------------------------------------------------------------- 墨量测量（工具/测试用）

static var _ts: TextServer = null
static var _rid := RID()

static func _ensure() -> void:
	if _rid.is_valid():
		return
	_ts = TextServerManager.get_primary_interface()
	_rid = _ts.create_font()
	_ts.font_set_data(_rid, FileAccess.get_file_as_bytes(FONT_PATH))
	_ts.font_set_antialiasing(_rid, TextServer.FONT_ANTIALIASING_GRAY)
	_ts.font_set_subpixel_positioning(_rid, TextServer.SUBPIXEL_POSITIONING_DISABLED)

## 单字墨量；< 0 = 这个字体没有这个字（会变豆腐块）。
static func ink(ch: String, size: int = 16) -> float:
	_ensure()
	if not _rid.is_valid():
		return -1.0
	var vi := Vector2i(size, 0)
	var idx := _ts.font_get_glyph_index(_rid, size, ch.unicode_at(0), 0)
	if idx == 0:
		return -1.0
	_ts.font_render_glyph(_rid, vi, idx)
	var ti := _ts.font_get_glyph_texture_idx(_rid, vi, idx)
	var img := _ts.font_get_texture_image(_rid, vi, ti)
	if img == null:
		return -1.0
	var uv := _ts.font_get_glyph_uv_rect(_rid, vi, idx)
	if uv.size.x < 1.0 or uv.size.y < 1.0:
		return -1.0
	var acc := 0.0
	for y in range(int(uv.position.y), int(uv.position.y + uv.size.y)):
		for x in range(int(uv.position.x), int(uv.position.x + uv.size.x)):
			acc += float(img.get_pixel(x, y).a)
	return acc / float(size * size)
