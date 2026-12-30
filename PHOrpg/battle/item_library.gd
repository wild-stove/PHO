class_name ItemLibrary
extends RefCounted
## 物品定义表：id -> ItemDefinition。扫一遍 ⟨res://data/items/⟩ 并缓存。
##
## 背包只存 id 与数量（那样才好入档），显示名与效果都从这里查。

const DIR := "res://data/items"

static var _cache: Dictionary = {}
static var _loaded: bool = false

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_cache.clear()
	var seen: Dictionary = {}
	# 1) Godot 4.4+ 导出安全 API：自动识别 .pck 里的 .remap 与二进制资源
	var entries: PackedStringArray = ResourceLoader.list_directory(DIR)
	if entries.is_empty():
		var dir := DirAccess.open(DIR)
		if dir != null:
			entries = dir.get_files()
	for raw in entries:
		var f := String(raw).trim_suffix(".remap")
		if not (f.ends_with(".tres") or f.ends_with(".res")):
			continue
		if seen.has(f):
			continue
		seen[f] = true
		var res = load(DIR + "/" + f)
		if res is ItemDefinition and String(res.id) != "":
			_cache[String(res.id)] = res

## 有定义就返回，没有返回 null（调用方自己决定怎么退化）。
static func get_item(id: String) -> ItemDefinition:
	ensure_loaded()
	return _cache.get(id)

static func has_item(id: String) -> bool:
	return get_item(id) != null

static func all_ids() -> Array:
	ensure_loaded()
	var out: Array = _cache.keys()
	out.sort()
	return out

## 显示名：查不到就退回 id —— 背包不认识具体物品，这里也不该崩。
static func display_name_of(id: String) -> String:
	var d := get_item(id)
	if d != null and String(d.display_name) != "":
		return String(d.display_name)
	return id

## 测试用：清掉缓存，让下一次调用重新扫。
static func reset_cache() -> void:
	_cache.clear()
	_loaded = false
