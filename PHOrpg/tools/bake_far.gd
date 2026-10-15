extends SceneTree

## 远景预烘：把整棵树按**远景自己的采样口径**烘成一张字模索引网格。
##   列 c -> 树 x = c * STEP + STEP/2 ；行 r -> 树 y = r * STEP + STEP/2
## 横竖同比例（STEP 树格 / 格），所以枝在远景里是真的横枝。
const MAGIC := 0x50484F46
## 块内子采样：单点采样会漏掉绝大多数叶团（远景等于空的，用户实测「完全看不到远景」）。
const SUB := 3

func _initialize() -> void:
	TreeSource.part = TreeSource.Part.LEAVES   # 远景只保留叶（设计定稿）
	TreeSource._ensure()
	var step: float = WorldTree.STEP
	var cols: int = WorldTree.GRID_COLS
	var rows: int = WorldTree.GRID_ROWS
	var half := step * 0.5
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
			# 块内 SUB×SUB 采样：拿下最密的一个字符，再按命中率往轻档挪。
			# 这样"一块里有几片叶"就体现为字符的密度，而不是全有全无。
			var hits := 0
			var best := " "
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
						best = ch
			if best_i < 0:
				continue
			var frac := float(hits) / float(SUB * SUB)
			var shift := int(round((1.0 - frac) * 4.0))
			var pick_i := clampi(best_i + shift, 0, ArtPalette.LEAF.size() - 1)
			var pick := String(ArtPalette.LEAF[pick_i][0])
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

## 这个字符在叶档里的位置（越小越密）
func _leaf_index(ch: String) -> int:
	for i in range(ArtPalette.LEAF.size()):
		if String(ArtPalette.LEAF[i][0]) == ch:
			return i
	return -1
	quit()
