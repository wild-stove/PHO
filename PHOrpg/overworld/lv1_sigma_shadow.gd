class_name Lv1SigmaShadow
extends Node2D
## 隐藏线走廊中的真实「Σ 虚影」：无任何台词与交互框，仅以半透明微颤 Σ 剪影静立前方，
## 玩家走近至 trigger_dist 内时无声散作微光粒子消逝（图 13 较淡 clarity=0.38，图 15 渐清晰 clarity=0.76）。

@export_range(0.15, 0.95) var clarity: float = 0.40
@export var trigger_dist: float = 135.0
@export var drift_dir: Vector2 = Vector2(0.0, 1.0)

var _time: float = 0.0
var _vanishing: bool = false
var _fade: float = 1.0
var _shards: Array = []

func _ready() -> void:
	z_index = 5
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if not _vanishing:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null and player.global_position.distance_to(global_position) <= trigger_dist:
			_start_vanish()
	else:
		_fade = maxf(0.0, _fade - delta * 1.65)
		for sh in _shards:
			sh["pos"] = (sh["pos"] as Vector2) + (sh["vel"] as Vector2) * delta
			sh["life"] = maxf(0.0, float(sh["life"]) - delta)
		if _fade <= 0.0 and _all_shards_dead():
			visible = false
			set_process(false)
			return
	queue_redraw()

func _all_shards_dead() -> bool:
	for sh in _shards:
		if float(sh["life"]) > 0.0:
			return false
	return true

func _start_vanish() -> void:
	_vanishing = true
	var glyphs := ["Σ", "·", "░", "▒", "✦"]
	for i in range(16):
		var ang := float(i) * TAU / 16.0
		var spd := 24.0 + float((i * 19) % 40)
		_shards.append({
			"pos": Vector2(cos(ang) * 10.0, sin(ang) * 14.0),
			"vel": Vector2(cos(ang), sin(ang)) * spd + drift_dir * 32.0,
			"ch": glyphs[i % glyphs.size()],
			"life": 0.65 + float(i % 4) * 0.12,
		})

func _draw() -> void:
	var f := NpcVisual._font()
	var a_base := clarity * _fade
	if a_base > 0.02:
		var bob := sin(_time * 2.2) * 4.0
		var jit := sin(_time * 17.0) * (1.5 if clarity > 0.6 else 3.2)
		var col_main := Color(0.92, 0.88, 1.0, a_base)
		var col_halo := Color(0.70, 0.56, 1.0, a_base * 0.35)
		draw_circle(Vector2(0.0, bob - 8.0), 28.0, col_halo)
		# 双层错位半透明 Σ 剪影
		draw_string(f, Vector2(-18.0 + jit, bob + 10.0), "Σ", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, Color(0.68, 0.56, 1.0, a_base * 0.45))
		draw_string(f, Vector2(-16.0 - jit * 0.4, bob + 10.0), "Σ", HORIZONTAL_ALIGNMENT_LEFT, -1, 46, col_main)
	for sh in _shards:
		var l: float = float(sh["life"])
		if l <= 0.0:
			continue
		var p: Vector2 = sh["pos"]
		draw_string(f, p, String(sh["ch"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.86, 0.80, 1.0, minf(l, 1.0) * clarity))
