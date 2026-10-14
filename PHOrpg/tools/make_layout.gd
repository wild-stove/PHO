extends SceneTree

## 生成「地图排版」网页用的几何数据：树是矢量（多边形），地图框是数据。
## 输出 res://tools/ref/layout_data.json → 由外面组装成独立 HTML。
func _initialize() -> void:
	TreeSource._ensure()
	var stride := TreeSource.NSAMP + 1
	var tx := float(TreeSource.TRUNK_X)
	var tree := ""
	var guides := ""
	# --- 主干 ---
	var up := ""
	var dn := ""
	var y := 0.0
	var dn_rev := []
	while y <= float(TreeSource.H):
		var iy := clampi(int(y), 0, TreeSource.H - 1)
		var cx := TreeSource._tx_lut[iy]
		var hw := TreeSource._th_lut[iy]
		up += "%.1f,%.1f " % [cx - hw, y]
		dn_rev.append([cx + hw, y])
		y += 6.0
	for k in range(dn_rev.size() - 1, -1, -1):
		dn += "%.1f,%.1f " % [dn_rev[k][0], dn_rev[k][1]]
	tree += "<polygon points='%s%s' fill='#4a6b52'/>" % [up, dn]
	guides += "<polyline points='%.1f,0 %.1f,2040' fill='none' stroke='#7fe0ff' stroke-width='4' stroke-dasharray='16 12' opacity='0.5'/>" % [tx, tx]
	# --- 大枝 ---
	var branch_lines := []
	for i in range(TreeSource._nb):
		var pts := PackedFloat32Array()
		for k in range(stride):
			var u := float(k) / float(TreeSource.NSAMP)
			pts.push_back(tx + TreeSource._b_dir[i] * (u * TreeSource._b_len[i]))
			pts.push_back(TreeSource._b_cy[i * stride + k])
		tree += "<polygon points='%s' fill='#456349'/>" % _caps(pts, _halfs(TreeSource._b_hw, i, stride), stride)
		guides += "<polyline points='%s' fill='none' stroke='#7fe0ff' stroke-width='4' stroke-dasharray='16 12' opacity='0.45'/>" % _line(pts)
		branch_lines.append(_line(pts))
	# --- 小枝 ---
	for i in range(TreeSource._nt):
		var p2 := PackedFloat32Array()
		var h2 := PackedFloat32Array()
		for k in range(stride):
			p2.push_back(TreeSource._t_cx[i * stride + k])
			p2.push_back(TreeSource._t_cy[i * stride + k])
			h2.push_back(TreeSource._t_hw[i * stride + k])
		tree += "<polygon points='%s' fill='#3f5c46'/>" % _caps(p2, h2, stride)
	# --- 地图 ---
	var maps := []
	for e in TreeSource.plan():
		var id := String(e["id"])
		var c: Vector2 = TreeSource.MAP_CENTER[id]
		var eg: Vector2 = e["eng"].size
		var m := {
			"id": id, "n": int(e["n"]), "kind": String(e["kind"]),
			"ew": int(eg.x), "eh": int(eg.y), "cx": c.x, "cy": c.y,
		}
		if TreeSource.SIDE_BRANCH.has(id):
			m["guide"] = branch_lines[int(TreeSource.SIDE_BRANCH[id])]
		maps.append(m)
	var payload := {
		"tree": tree, "guides": guides, "maps": maps,
		"cellW": TreeSource.W, "cellH": TreeSource.H,
		"screenCols": TreeSource.SCREEN_COLS, "screenRows": TreeSource.SCREEN_ROWS,
	}
	var f := FileAccess.open("res://tools/ref/layout_data.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(payload))
	f.close()
	print("LAYOUT_OK maps=", maps.size(), " treebytes=", tree.length())
	quit()

static func _halfs(src: PackedFloat32Array, i: int, stride: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in range(stride):
		out.push_back(src[i * stride + k])
	return out

## 沿中心线采样 + 半宽 → 上下两条边 → 多边形点串
static func _caps(pts: PackedFloat32Array, hw: PackedFloat32Array, stride: int) -> String:
	var a := ""
	var b := ""
	for k in range(stride):
		var px := pts[k * 2]
		var py := pts[k * 2 + 1]
		var k0 := maxi(0, k - 1)
		var k1 := mini(stride - 1, k + 1)
		var vx := pts[k1 * 2] - pts[k0 * 2]
		var vy := pts[k1 * 2 + 1] - pts[k0 * 2 + 1]
		var vl := sqrt(vx * vx + vy * vy)
		var nx := 0.0
		var ny := 0.0
		if vl > 0.0001:
			nx = -vy / vl
			ny = vx / vl
		a += "%.1f,%.1f " % [px + nx * hw[k], py + ny * hw[k]]
		b = "%.1f,%.1f " % [px - nx * hw[k], py - ny * hw[k]] + b
	return a + b

static func _line(pts: PackedFloat32Array) -> String:
	var s := ""
	for k in range(pts.size() / 2):
		s += "%.1f,%.1f " % [pts[k * 2], pts[k * 2 + 1]]
	return s
