extends SceneTree

## 把工程的节点表写回场景 —— 编辑器（HTML）导出的 JSON 直接落到 .tscn，
## 之后由 .bat 接着启动游戏，**不需要经过 agent**。
##   可改：判定框/门/战斗/存档/落点 的位置与尺寸
##   可增：判定框、存档点（其它种类要连连接关系一起写，暂不新增）
##   可删：以上任意种类
const JSON_PATH := "res://tools/ref/engine_edit_in.json"
const SCENE_OF := {"lv0_root": "tree_root", "lv0_lower": "tree_lower"}
const KIND_PATH := {
	"static_rect": "res://overworld/static_rect.gd",
	"portal": "res://overworld/portal.gd",
	"battle_trigger": "res://battle/battle_trigger.gd",
	"save_point": "res://overworld/save_point.gd",
}
var added := 0
var moved := 0
var removed := 0
var skipped: Array = []

func _initialize() -> void:
	# 每张图一个文件：engine_edit_<map_id>.json（editor 分别导出）。
	# 也兼容旧的整包 engine_edit_in.json —— 名字同样以 engine_edit_ 开头，一起读。
	var data := {}
	var dir := DirAccess.open("res://tools/ref")
	if dir == null:
		print("APPLY_ERR 打不开 res://tools/ref")
		quit()
		return
	var names := dir.get_files()
	names.sort()
	for fn in names:
		if not (fn.begins_with("engine_edit_") and fn.ends_with(".json")):
			continue
		var txt := FileAccess.get_file_as_string("res://tools/ref/" + fn)
		var d = JSON.parse_string(txt)
		if typeof(d) != TYPE_DICTIONARY:
			print("APPLY_WARN 跳过解析失败的 ", fn)
			continue
		var ks: Array = d.keys()
		ks.sort()
		var took := []
		var bad := []
		for k in ks:
			# 严格校验：必须是 [{n,k,x,y,w,h}, ...]，否则宁可跳过（别把编辑器自己的数据文件当节点表写进场景）
			var arr = d[k]
			if typeof(arr) != TYPE_ARRAY:
				bad.append(String(k))
				continue
			var ok := true
			for n in arr:
				if typeof(n) != TYPE_DICTIONARY or not n.has("n") or not n.has("k"):
					ok = false
					break
			if not ok:
				bad.append(String(k))
				continue
			data[k] = arr
			took.append(String(k))
		print("  读入 %s -> %s%s" % [fn, ", ".join(took), ("（跳过不成形的：%s）" % ", ".join(bad)) if bad.size() > 0 else ""])
	if data.is_empty():
		# 没有导出文件 = 没有要应用的改动，直接进游戏（不是错误）
		var refreshed := _refresh_editor_data()
		print("APPLY_SKIP res://tools/ref 下没有 engine_edit_*.json —— 没改动，直接启动游戏（编辑器数据%s）" % refreshed)
		quit()
		return
	var out := ""
	for id in data.keys():
		out += "%s\n" % _apply(String(id), data[id])
	var refreshed := _refresh_editor_data()
	var skip_note := "" if skipped.is_empty() else ("\n  跳过无法新建：%s（要连连接/定义属性一起写，请在编辑器里删掉重加或手工改场景）" % ", ".join(skipped))
	print("APPLY_OK 新增 %d 移动/改尺寸 %d 删除 %d，编辑器数据%s%s\n%s" % [added, moved, removed, refreshed, skip_note, out])
	quit()

## 把当前场景状态重新写进 ⟨工程层编辑器.data.js⟩（含干净底图的 base64），
## 这样"改完 → 应用 → 进游戏 → 下次打开工具"看到的是同一份真源。
func _refresh_editor_data() -> String:
	var data := {}
	for id in TreeSource.PLAN_ORDER:
		var key := String(id).replace("lv0_", "")
		if key == "root":
			key = "tree_root"
		elif key == "lower":
			key = "tree_lower"
		var eng: Vector2i = TreeSource.MAP_ENG[id]
		var png := FileAccess.get_file_as_bytes("res://tools/ref/map_%s_clean.png" % key)
		var nodes := []
		for n in _read_nodes("res://maps/%s.tscn" % key):
			nodes.append({"n": n["n"], "k": n["k"], "x": n["x"], "y": n["y"], "w": n["w"], "h": n["h"]})
		data[id] = {"eng": [eng.x, eng.y], "img": Marshalls.raw_to_base64(png), "nodes": nodes}
	var f := FileAccess.open("E:/2D RPG/工程层编辑器.data.js", FileAccess.WRITE)
	if f == null:
		return "（写编辑器数据失败）"
	f.store_string("window.EDIT_DATA = " + JSON.stringify(data) + ";")
	f.close()
	return "已刷新"

## 读场景里的可编辑节点（与编辑器同一种形状）
func _read_nodes(path: String) -> Array:
	var src := FileAccess.get_file_as_string(path)
	var cut := src.find("[node ")
	if cut < 0:
		return []
	var head := src.substr(0, cut)
	var ext := {}
	for line in head.split("\n"):
		if line.begins_with("[ext_resource") and line.contains("type=\"Script\""):
			var p := _between(line, "path=\"res://", "\"")
			var i := _between(line, " id=\"", "\"")
			var u := _between(line, " uid=\"", "\"")
			if p != "":
				if i != "":
					ext[i] = "res://" + p
				if u != "":
					ext[u] = "res://" + p
	var out := []
	for b in src.substr(cut).split("[node "):
		if b.strip_edges() == "":
			continue
		var nm := _between(b, "name=\"", "\"")
		var sid := _between(b, "script = ExtResource(\"", "\")")
		var kind := ""
		if sid != "" and ext.has(sid):
			kind = String(ext[sid]).get_file().get_basename()
		elif b.contains("type=\"Marker2D\""):
			kind = "marker"
		if nm == "" or kind == "" or kind == "map_root" or kind == "scenery":
			continue
		var pv := _vec(b, "position")
		var sv := _vec(b, "size")
		out.append({"n": nm, "k": kind, "x": pv.x, "y": pv.y, "w": sv.x, "h": sv.y})
	return out

func _vec(b: String, prop: String) -> Vector2:
	var i := b.find(prop + " = Vector2(")
	if i < 0:
		return Vector2.ZERO
	i += (prop + " = Vector2(").length()
	var j := b.find(")", i)
	var parts := b.substr(i, j - i).split(",")
	if parts.size() < 2:
		return Vector2.ZERO
	return Vector2(float(parts[0]), float(parts[1]))

func _apply(id: String, nodes: Array) -> String:
	var scene := "res://maps/%s.tscn" % String(SCENE_OF.get(id, id.replace("lv0_", "")))
	var src := FileAccess.get_file_as_string(scene)
	if src == "":
		return "  %s: 读不到场景" % id
	var cut := src.find("[node ")
	var head := src.substr(0, cut)
	var body := src.substr(cut)
	var ext := {}          # 引用串(id 或 uid) -> 脚本路径
	for line in head.split("\n"):
		if line.begins_with("[ext_resource") and line.contains("type=\"Script\""):
			var p := _between(line, "path=\"res://", "\"")
			var i := _between(line, " id=\"", "\"")     # 注意前导空格：否则会匹配到 uid=" 里的 id="
			var u := _between(line, " uid=\"", "\"")
			if p != "":
				if i != "":
					ext[i] = "res://" + p
				if u != "":
					ext[u] = "res://" + p
	# 场景已有节点：按块解析
	var blocks := []
	for b in body.split("[node "):
		if b.strip_edges() == "":
			continue
		blocks.append("[node " + b)
	var have := {}         # name -> {kind, text}
	for b in blocks:
		var nm := _between(b, "name=\"", "\"")
		var sid := _between(b, "script = ExtResource(\"", "\")")
		var kind := ""
		if sid != "" and ext.has(sid):
			kind = String(ext[sid]).get_file().get_basename()
		elif b.contains("type=\"Marker2D\""):
			kind = "marker"
		if nm != "" and kind != "":
			have[nm] = {"kind": kind, "text": b}
	var wanted := {}
	for n in nodes:
		wanted[String(n["n"])] = n
	var keep := []
	var used := {}
	for b in blocks:
		var nm := _between(b, "name=\"", "\"")
		if not have.has(nm):
			keep.append(b)
			continue
		var kind: String = have[nm]["kind"]
		if kind == "marker":
			if wanted.has(nm):
				keep.append(_move(b, wanted[nm]))
				used[nm] = true
				moved += 1
			else:
				removed += 1
			continue
		if not KIND_PATH.has(kind):
			keep.append(b)
			continue
		if wanted.has(nm):
			keep.append(_place(b, wanted[nm], kind))
			used[nm] = true
			moved += 1
		else:
			removed += 1
	# 新增：判定框 / 存档点
	for nm in wanted.keys():
		if used.has(nm):
			continue
		var n = wanted[nm]
		var kind := String(n["k"])
		if kind == "marker":
			keep.append("[node name=\"%s\" type=\"Marker2D\" parent=\".\"]\nposition = Vector2(%s, %s)\n\n" % [nm, _num(n["x"]), _num(n["y"])])
			added += 1
			continue
		# 只新建"自包含"的种类：判定框、存档点。
		# 门/战斗/落点带着连接或定义属性（target_map、definition…），凭空造会造出坏节点 —— 宁可跳过并报出来。
		if kind != "static_rect" and kind != "save_point":
			skipped.append("%s(%s)" % [nm, kind])
			continue
		var sid2 := _ext_id(head, KIND_PATH[kind])
		if sid2 == "":
			# 表头里没有这种脚本 -> 补一条 ext_resource
			sid2 = "9_%s" % kind
			head += "[ext_resource type=\"Script\" path=\"%s\" id=\"%s\"]\n" % [KIND_PATH[kind], sid2]
		keep.append("[node name=\"%s\" type=\"Node2D\" parent=\".\"]\nposition = Vector2(%s, %s)\nscript = ExtResource(\"%s\")\nsize = Vector2(%s, %s)\n\n" % [
			nm, _num(n["x"]), _num(n["y"]), sid2, _num(n["w"]), _num(n["h"])])
		added += 1
	var seen := {}
	for b in keep:
		var n2 := _between(b, "name=\"", "\"")
		if n2 == "":
			continue
		if seen.has(n2):
			return "  %s: ！！节点名重复 %s，已放弃写入" % [id, n2]
		seen[n2] = true
	for i in range(keep.size()):
		var blk := String(keep[i])
		if not blk.ends_with("\n"):
			keep[i] = blk + "\n"
	var fout := FileAccess.open(scene, FileAccess.WRITE)
	fout.store_string(head + "".join(keep))
	fout.close()
	return "  %s: %d 块" % [id, keep.size()]

func _move(b: String, n) -> String:
	var re := RegEx.new()
	re.compile("position = Vector2\\([^)]*\\)")
	return re.sub(b, "position = Vector2(%s, %s)" % [_num(n["x"]), _num(n["y"])], false)

func _place(b: String, n, kind: String) -> String:
	var r := b
	var re := RegEx.new()
	re.compile("position = Vector2\\([^)]*\\)")
	r = re.sub(r, "position = Vector2(%s, %s)" % [_num(n["x"]), _num(n["y"])], false)
	re.compile("size = Vector2\\([^)]*\\)")
	r = re.sub(r, "size = Vector2(%s, %s)" % [_num(n["w"]), _num(n["h"])], false)
	# 原本没有 size 的（门可能没有）就补一行
	if not r.contains("size = Vector2"):
		r = r.replace("script = ", "size = Vector2(%s, %s)\nscript = " % [_num(n["w"]), _num(n["h"])])
	return r

func _ext_id(head: String, path: String) -> String:
	for line in head.split("\n"):
		if line.begins_with("[ext_resource") and line.contains("path=\"%s\"" % path):
			return _between(line, " id=\"", "\"")
	return ""

func _between(s: String, a: String, b: String) -> String:
	var i := s.find(a)
	if i < 0:
		return ""
	i += a.length()
	var j := s.find(b, i)
	return s.substr(i, j - i) if j >= i else ""

func _num(v) -> String:
	# 跟 Godot 自己写 .tscn 的格式对齐（去掉多余的尾零），否则往返测试会因格式差异报脏
	var x := float(v)
	if absf(x - roundf(x)) < 0.001:
		return str(int(roundf(x)))
	var s := "%.3f" % x
	while s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	if s.ends_with("."):
		s = s.substr(0, s.length() - 1)
	return s
