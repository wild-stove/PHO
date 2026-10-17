extends SceneTree

## 把「近景编辑器」下载的 JSON 装进游戏数据目录（.bat 会先把拖进来的文件拷到
## res://tools/ref/near_import.json，并把原文件名当参数传进来）：
##   res://data/near/<key>.json   单图 {"<map_id>": {ops, cells}} 或 全部（多个 map_id 键）
##   res://data/near/styles.json  样式库 {"<style_id>": {name, kind, cells}}
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var src := "res://tools/ref/near_import.json"
	if not FileAccess.file_exists(src):
		print("NEAR_IMPORT_ERR 没有 res://tools/ref/near_import.json")
		quit(1)
		return
	var v: Variant = JSON.parse_string(FileAccess.open(src, FileAccess.READ).get_as_text())
	if not (v is Dictionary or v is Array):
		print("NEAR_IMPORT_ERR JSON 解析失败")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/near/"))
	var written: Array = []
	var d: Dictionary = v if v is Dictionary else {}
	if v is Array:
		# 直接就是样式数组
		_written_style(v)
		written.append("styles.json")
	elif _looks_like_colors(d):
		_write("colors.json", JSON.stringify(d, "  ") + "\n")
		_write("colors.js", "window.NEAR_COLORS = " + JSON.stringify(d) + ";\n")
		written.append("colors.json")
	elif _looks_like_styles(d):
		_written_style(d)
		written.append("styles.json")
	else:
		var extra_styles: Dictionary = {}
		for k in d.keys():
			var key := String(k)
			if not key.begins_with("lv0_"):
				continue
			var body: Dictionary = d[k]
			body = _with_colors(body, extra_styles)
			_write(NearOverlay.map_key(key) + ".json", JSON.stringify({key: body}))
			written.append(NearOverlay.map_key(key) + ".json")
		if not extra_styles.is_empty():
			_merge_styles(extra_styles)
			written.append("styles.json(合并 " + str(extra_styles.size()) + " 个)")
		# 单图文件没带地图键时，用文件名当键
		if written.is_empty() and args.size() > 0:
			var base := String(args[0]).replace(".json", "")
			if d.has("ops") or d.has("cells"):
				_write(base + ".json", JSON.stringify({"lv0_" + base: d}))
				written.append(base + ".json")
	_write_bundle()
	NearOverlay.clear_cache()
	print("NEAR_IMPORT ok=%s files=%s" % [not written.is_empty(), JSON.stringify(written)])
	quit(0 if not written.is_empty() else 1)

## 地图文件里自带的 _styles 收集起来（并集），并把 op 缺的 color 按种类补上
func _with_colors(body: Dictionary, acc: Dictionary) -> Dictionary:
	for k in body.get("_styles", {}).keys():
		acc[k] = body["_styles"][k]
	var kind_col := {"platform": "#ffd479", "object": "#8fe3ff", "texture": "#c8b6ff", "other": "#ff9ec4"}
	for op in body.get("ops", []):
		if op is Dictionary:
			# 相位功能已移除：导入时直接丢掉 ax/ay，免得老文件又把它带回来
			(op as Dictionary).erase("ax")
			(op as Dictionary).erase("ay")
		if op is Dictionary and not (op as Dictionary).has("color"):
			var st: Dictionary = acc.get(String((op as Dictionary).get("style", "")), {})
			(op as Dictionary)["color"] = kind_col.get(String(st.get("kind", "other")), "#ffd479")
	return body

func _merge_styles(extra: Dictionary) -> void:
	var path := "res://data/near/styles.json"
	var cur: Dictionary = {}
	if FileAccess.file_exists(path):
		var v: Variant = JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text())
		if v is Dictionary:
			cur = v
	for k in extra.keys():
		cur[k] = extra[k]
	_write("styles.json", JSON.stringify(cur))
	_write("styles.js", "window.NEAR_STYLES = " + JSON.stringify(cur) + ";\n")

## 写一份编辑器可直接 <script> 加载的项目快照（file:// 下拿不到本地文件，也调不了目录选择器）
func _write_bundle() -> void:
	var maps: Dictionary = {}
	var dd := DirAccess.open("res://data/near/")
	if dd != null:
		for f in dd.get_files():
			if not f.ends_with(".json") or f == "styles.json":
				continue
			var v: Variant = JSON.parse_string(FileAccess.open("res://data/near/" + f, FileAccess.READ).get_as_text())
			if v is Dictionary:
				# 只收地图键：colors.json / 其它数据文件的键（platform、brush…）不能混进 maps
				for k in (v as Dictionary).keys():
					if String(k).begins_with("lv0_"):
						maps[k] = (v as Dictionary)[k]
	var styles: Dictionary = {}
	var sv: Variant = JSON.parse_string(FileAccess.open("res://data/near/styles.json", FileAccess.READ).get_as_text()) if FileAccess.file_exists("res://data/near/styles.json") else null
	if sv is Dictionary:
		styles = sv
	var bundle := {"generated": Time.get_datetime_string_from_system(true), "maps": maps, "styles": styles}
	_write("_bundle.js", "window.NEAR_SAVED = " + JSON.stringify(bundle) + ";\n")

func _write(name: String, text: String) -> void:
	var f := FileAccess.open("res://data/near/" + name, FileAccess.WRITE)
	f.store_string(text)
	f.close()

## 颜色表的样子：键都是 platform/object/texture/brush/tint 这类，值不是字典
func _looks_like_colors(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	for k in d.keys():
		var key := String(k)
		if key in ["platform", "object", "texture", "brush", "tint"]:
			var v: Variant = d[k]
			if not (v is Dictionary):
				return true
	return false

func _written_style(data) -> void:
	_write("styles.json", JSON.stringify(data))
	_write("styles.js", "window.NEAR_STYLES = " + JSON.stringify(data) + ";\n")

## 样式库的样子：键不是地图 id，值是带 cells 的字典
func _looks_like_styles(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	for k in d.keys():
		if String(k).begins_with("lv0_"):
			return false
	for k in d.keys():
		var val = d[k]
		if val is Dictionary and (val as Dictionary).has("cells"):
			return true
	return false
