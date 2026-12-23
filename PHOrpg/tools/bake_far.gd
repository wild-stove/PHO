extends SceneTree

## 远景预烘：把整棵树按**远景自己的采样口径**烘成一张字模索引网格。
##   列 c -> 树 x = c * STEP + STEP/2 ；行 r -> 树 y = r * STEP + STEP/2
## 横竖同比例（STEP 树格 / 格），所以枝在远景里是真的横枝。
##
## 视觉层次（方案 B · 蓝图复平面）：
##   1. 主树冠叶团（TreeSource.Part.LEAVES）：真实保留大树骨架轮廓，用数学叶符号表现云团疏密；
##   2. 外层疏叶晕与远景抽象符号云：填充高空与枝间大片纯黑空洞，随 WorldTree 视差滚动体现纵深，
##      同时绝不污染近景 Scenery。
const MAGIC := 0x50484F46
const SUB := 3

func _h2(a: int, b: int) -> int:
	var h := a * 374761393 + b * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))

func _h01(a: int, b: int) -> float:
	return float(_h2(a, b) % 10007) / 10007.0

## 外层远景云团/高数抽象背景层：在树冠外围空域提供柔和的多层树冠阴影与极稀疏蓝图刻线/符号雾，
## 让玩家在空旷区域移动时依然有明确的视差深度感。
func _bg_canopy_char(c: int, r: int, cols: int, rows: int) -> String:
	var tx := float(c) * WorldTree.STEP
	var ty := float(r) * WorldTree.STEP
	# 1) 柔和的远景大冠云团（多频正弦 + 椭圆树冠包络，高空/中层更丰富、树根以下渐隐）
	var nx := (tx - float(TreeSource.TRUNK_X)) / 2700.0
	var ny := (ty - 920.0) / 1020.0
	var crown := 1.0 - (nx * nx * 0.85 + ny * ny * 0.95)
	var wave := sin(float(c) * 0.085 + sin(float(r) * 0.06) * 2.1) * 0.5 \
		+ cos(float(r) * 0.11 - float(c) * 0.045) * 0.35 \
		+ sin((float(c) + float(r)) * 0.035) * 0.25
	var cloud := crown * 0.72 + wave * 0.34
	if cloud > 0.30 and ty < float(TreeSource.H - 40):
		var d := clampf((cloud - 0.30) / 0.75, 0.0, 1.0)
		var rnd := _h01(c * 7 + 3, r * 11 + 5)
		if rnd < 0.18 + d * 0.55:
			# 远景叶云：用中轻档数学叶符号，密度随云团核心变化
			var idx := clampi(int(round((1.0 - d) * 11.0)) + 2 + (_h2(c, r) % 3), 2, ArtPalette.LEAF.size() - 1)
			return String(ArtPalette.LEAF[idx][0])
	# 2) 极淡的蓝图坐标刻度（每 24×16 远景格一个十字/小点，强化复平面视差参照，不喧宾夺主）
	if c % 24 == 0 and r % 16 == 0:
		return "┼"
	if (c % 24 == 0 and r % 4 == 0) or (r % 16 == 0 and c % 6 == 0):
		return "·"
	return " "

func _initialize() -> void:
	TreeSource.part = TreeSource.Part.LEAVES
	TreeSource._ensure()
	var step: float = WorldTree.STEP
	var cols: int = WorldTree.GRID_COLS
	var rows: int = WorldTree.GRID_ROWS
	var chs: Array = TreeSource.palette_chars()
	var table := ""
	var imap := {}
	for i in range(chs.size()):
		table += String(chs[i])
		imap[String(chs[i])] = i
	var data := PackedByteArray()
	data.resize(cols * rows)
	var t0 := Time.get_ticks_msec()
	var nonblank := 0
	var miss := 0
	var sub_step := step / float(SUB)
	for r in range(rows):
		var base := r * cols
		for c in range(cols):
			var hits := 0
			var best_i := -1
			for sy in range(SUB):
				for sx in range(SUB):
					var x := float(c) * step + (float(sx) + 0.5) * sub_step
					var y := float(r) * step + (float(sy) + 0.5) * sub_step
					var ch := TreeSource.char_at(x, y)
					if ch == " " or not imap.has(ch):
						continue
					hits += 1
					var li := _leaf_index(ch)
					if li >= 0 and (best_i < 0 or li < best_i):
						best_i = li
			var pick := " "
			if best_i >= 0:
				# 保留实测叶团清晰层次，不再过度压淡（shift 0..2）
				var frac := float(hits) / float(SUB * SUB)
				var shift := int(round((1.0 - frac) * 2.0))
				var pick_i := clampi(best_i + shift, 0, ArtPalette.LEAF.size() - 3)
				pick = String(ArtPalette.LEAF[pick_i][0])
			else:
				pick = _bg_canopy_char(c, r, cols, rows)
			if pick == " ":
				continue
			var k: int = int(imap.get(pick, 0))
			data[base + c] = k
			if k != 0:
				nonblank += 1
	var tb := table.to_utf8_buffer()
	var f := FileAccess.open("res://overworld/far_grid.bin", FileAccess.WRITE)
	f.store_32(MAGIC)
	f.store_32(cols)
	f.store_32(rows)
	f.store_32(int(round(step * 1000.0)))
	f.store_32(TreeSource.W)
	f.store_32(TreeSource.H)
	f.store_32(tb.size())
	f.store_buffer(tb)
	f.store_buffer(data)
	f.close()
	print("FAR_BAKE step=%.1f sub=%d cols=%d rows=%d nonblank=%d (%.1f%%) bytes=%d miss=%d msec=%d" % [
		step, SUB, cols, rows, nonblank, 100.0 * float(nonblank) / float(cols * rows), data.size(), miss, Time.get_ticks_msec() - t0])
	quit()

func _leaf_index(ch: String) -> int:
	for i in range(ArtPalette.LEAF.size()):
		if String(ArtPalette.LEAF[i][0]) == ch:
			return i
	return -1
