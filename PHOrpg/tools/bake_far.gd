extends SceneTree

## 远景预烘：把整棵树按**远景自己的采样口径**烘成一张字模索引网格。
##   列 c -> 树 x = c * (W / FAR_COLS)          （横跨整棵树，240 列）
##   行 r -> 树 y = r * CELL.y / UNIT_PX        （远景空间 12px 一行）
## 行数 = ceil(H * UNIT_PX / CELL.y) = 3961 —— 远景空间本来就有这么高。
## 运行时只做「切片 + 查表」，不再逐格调用 char_at。
const MAGIC := 0x50484F46

func _initialize() -> void:
	TreeSource.part = TreeSource.Part.LEAVES   # 远景只保留叶（设计定稿）
	TreeSource._ensure()
	var cols: int = WorldTree.FAR_COLS
	var unit: float = WorldTree.UNIT_PX
	var step_px: float = WorldTree.CELL.y
	var rows := int(ceil(float(TreeSource.H) * unit / step_px))
	var stride := float(TreeSource.W) / float(cols)
	var chs: Array = [" "]
	for c in TreeSource.NEEDLE:
		chs.append(String(c))
	for c in TreeSource.RAMP:
		chs.append(String(c))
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
	for r in range(rows):
		var ty := (float(r) * step_px) / unit
		var base := r * cols
		for c in range(cols):
			var ch := TreeSource.char_at(float(c) * stride, ty)
			if not imap.has(ch):
				miss += 1
				continue
			var k: int = imap[ch]
			data[base + c] = k
			if k != 0:
				nonblank += 1
	var tb := table.to_utf8_buffer()
	var f := FileAccess.open("res://overworld/far_grid.bin", FileAccess.WRITE)
	f.store_32(MAGIC)
	f.store_32(cols)
	f.store_32(rows)
	f.store_32(TreeSource.W)
	f.store_32(TreeSource.H)
	f.store_32(tb.size())
	f.store_buffer(tb)
	f.store_buffer(data)
	f.close()
	print("FAR_BAKE cols=%d rows=%d nonblank=%d bytes=%d miss=%d msec=%d" % [
		cols, rows, nonblank, data.size(), miss, Time.get_ticks_msec() - t0])
	quit()
