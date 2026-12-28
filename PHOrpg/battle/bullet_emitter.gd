class_name BulletEmitter
extends Node2D
## 弹幕发射器：按 BulletPattern 的节奏把字符粒子发进一个 GlyphField。
##
## 它**不**负责运动 —— 运动由 field 上的 motions 决定（见 configure_field）。
## 一个 pattern 配一个 field 是最稳的用法：多个 pattern 共用一个 field 会互相覆盖运动栈。

signal volley(pattern_id: String, count: int)

@export var pattern: BulletPattern
@export var field: GlyphField
## 本发射器只在某个战斗阶段工作；-1 = 所有阶段
@export var phase_index: int = -1
@export var offset: Vector2 = Vector2.ZERO
@export var active: bool = true
## 动态瞄准方向覆盖（零向量 = 用 pattern.direction）。不修改共享 BulletPattern 资源。
var direction_override: Vector2 = Vector2.ZERO
## 发射间隔倍率（1.0 = 原速，> 1.0 = 放宽发射间隔；由「寻思」理解减压驱动，无上限）
var interval_scale: float = 1.0

var _elapsed: float = 0.0
var _since_last: float = 0.0
var _emitted: int = 0

func _ready() -> void:
	if pattern != null and field != null:
		configure_field()

func set_pattern(p: BulletPattern) -> void:
	pattern = p
	_elapsed = 0.0
	_since_last = 0.0
	_emitted = 0
	if pattern != null and field != null:
		configure_field()

## 把本 pattern 的运动/外观栈写进 field。切阶段时调用一次即可。
func configure_field() -> void:
	if pattern == null or field == null:
		return
	field.motions = pattern.build_motions()
	field.appearances = pattern.build_appearances()
	if field.font == null:
		field.font = ThemeDB.fallback_font

func applies_to_phase(idx: int) -> bool:
	if pattern == null:
		return false
	if pattern.phase_index < 0:
		return true
	return pattern.phase_index == idx

func is_running() -> bool:
	if not active or pattern == null or field == null:
		return false
	if not applies_to_phase(phase_index):
		return false
	if _elapsed < pattern.start_delay:
		return false
	if pattern.duration >= 0.0 and _elapsed - pattern.start_delay > pattern.duration:
		return false
	return true

func _process(delta: float) -> void:
	_elapsed += delta
	if not is_running():
		return
	_since_last += delta
	if _since_last < pattern.interval * maxf(interval_scale, 0.1):
		return
	_since_last = 0.0
	fire()

## 立刻发一轮（不限节奏）。返回生成的弹幕数。
func fire() -> int:
	if pattern == null or field == null:
		return 0
	var dirs := pattern.emitter_directions(pattern.emitters)
	if direction_override.length_squared() > 0.0001:
		var rot := pattern.base_direction().angle_to(direction_override.normalized())
		for i in range(dirs.size()):
			dirs[i] = (dirs[i] as Vector2).rotated(rot)
	var origin := global_position + offset
	var made := 0
	for d in dirs:
		var spawn: Vector2 = origin
		if pattern.emitter_radius > 0.0:
			spawn = origin + (d as Vector2).normalized() * pattern.emitter_radius
		var p = field.acquire()
		p.ch = pattern.glyph_at(_emitted)
		p.pos = spawn
		p.home = spawn
		p.font_size = pattern.font_size
		p.color = pattern.color
		p.lifetime = pattern.lifetime
		p.is_bullet = pattern.is_bullet
		p.damage = pattern.damage
		p.hit_radius = pattern.hit_radius
		p.seed_value = _emitted * 2654435761
		pattern.build_seeder().seed(p, made, dirs.size(), {"dir": d, "origin": origin})
		_emitted += 1
		made += 1
	volley.emit(pattern.id, made)
	return made

func emitted_count() -> int:
	return _emitted

func reset_emitter() -> void:
	_elapsed = 0.0
	_since_last = 0.0
	_emitted = 0
