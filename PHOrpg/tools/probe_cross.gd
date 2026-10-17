extends SceneTree
func _initialize() -> void:
	var raw := FileAccess.open("res://tools/ref/near_grid_check.txt", FileAccess.READ).get_as_text()
	var d: Dictionary = JSON.parse_string(raw)
	var ov := NearOverlay.new()
	ov.styles = {"t": {"name": "t", "cells": ["ab", "cd"]}}
	ov.ops = d["ops"]
	ov.cells = [[1, 1, "#"]]
	var lines: Array = []
	for y in 12:
		lines.append("............")
	ov.apply(lines)
	var out: Array = []
	for l in lines:
		out.append(String(l))
	var same := JSON.stringify(out) == JSON.stringify(d["grid"])
	print("CROSS_CHECK same=%s" % same)
	if not same:
		print("  编辑器 ", JSON.stringify(d["grid"]))
		print("  游戏   ", JSON.stringify(out))
	quit()
