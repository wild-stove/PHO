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
	elif _looks_like_styles(d):
		_written_style(d)
		written.append("styles.json")
	else:
		for k in d.keys():
			var key := String(k)
			if not key.begins_with("lv0_"):
				continue
			_write(NearOverlay.map_key(key) + ".json", JSON.stringify({key: d[k]}))
			written.append(NearOverlay.map_key(key) + ".json")
		# 单图文件没带地图键时，用文件名当键
		if written.is_empty() and args.size() > 0:
			var base := String(args[0]).replace(".json", "")
			if d.has("ops") or d.has("cells"):
				_write(base + ".json", JSON.stringify({"lv0_" + base: d}))
				written.append(base + ".json")
	NearOverlay.clear_cache()
	print("NEAR_IMPORT ok=%s files=%s" % [not written.is_empty(), JSON.stringify(written)])
	quit(0 if not written.is_empty() else 1)

func _write(name: String, text: String) -> void:
	var f := FileAccess.open("res://data/near/" + name, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _written_style(data) -> void:
	_write("styles.json", JSON.stringify(data))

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
