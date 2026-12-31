class_name Lv1WallOccluder
extends Node2D
## 3/4 Top-Down 墙体前景遮挡层（z_index = 12，高于 PlayerVisual 的 z_index = 8）。
## 当主角走到某面立体墙/门柱的北侧（背后，即 player.y < wall.sort_y）时，
## 把该墙体的全部 12×18 字符格重绘在主角前面，实现真实的 3/4 透视遮挡关系；
## 当主角走到墙体南侧（前面）时则不遮挡，主角正常显示在墙体前方。

const CELL_W := 12.0
const CELL_H := 18.0

## 每项：{ "sort_y": float, "cells": Array[Dictionary] }
var wall_groups: Array = []

func _ready() -> void:
	z_as_relative = false
	z_index = 12

func _process(_delta: float) -> void:
	if not wall_groups.is_empty():
		queue_redraw()

func _draw() -> void:
	if wall_groups.is_empty():
		return
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	var py_player := p.global_position.y
	var f := NpcVisual._font()
	for gv in wall_groups:
		var g: Dictionary = gv
		# 只要主角脚底位于墙体北缘以北（走到墙背后），该墙整体渲染到主角前方
		if py_player < float(g["sort_y"]):
			var cells: Array = g["cells"]
			for cv in cells:
				var cell: Dictionary = cv
				var px: float = cell["x"]
				var py: float = cell["y"]
				draw_rect(Rect2(px, py, CELL_W + 0.5, CELL_H + 0.5), cell["bg"], true)
				var ch: String = cell["ch"]
				if ch != "" and ch != " ":
					draw_string(f, Vector2(px, py + CELL_H - 3.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cell["fg"])
