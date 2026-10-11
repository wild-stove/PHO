extends Node2D
## M1 性能/视觉基线：循环爆破 2048 个字符，并把实测数据打进游戏日志。
## 数据由游戏进程自报，不依赖外部轮询时机。

@export var columns: int = 64
@export var rows: int = 32
@export var cell_size: Vector2 = Vector2(14.0, 20.0)
@export var font_size: int = 14
@export var burst_lifetime: float = 4.0
@export var gap: float = 0.4
@export var loops: int = -1
@export var freeze_after: float = 1.1   # 爆破后多久冻结 field，用于截图取证

const CENTER := Vector2(640.0, 360.0)

var field: GlyphField
var grid: GlyphGrid
var _t: float = 0.0
var _phase: String = "hold"
var _bursts: int = 0
var _peak: int = 0
var _fps_min: int = 9999
var _step_usec_max: int = 0
var _report_accum: float = 0.0
var _burst_time: float = 0.0
var _frozen: bool = false

func _ready() -> void:
	var f: Font = ThemeDB.fallback_font

	field = GlyphField.new()
	field.name = "Field"
	field.font = f
	field.default_font_size = font_size
	field.default_lifetime = burst_lifetime
	# 三个运动块叠加：飞出去 -> 被阻力刹住 -> 边落边散
	field.motions = [
		GlyphMotions.Linear.new(),
		GlyphMotions.Drag.new(1.1),
		GlyphMotions.Gravity.new(Vector2(0.0, 70.0)),
	]
	# 缩小淡出 + 换字乱码
	field.appearances = [
		GlyphAppearances.Shrink.new(1.0, 0.35),
		GlyphAppearances.Scramble.new("!@#$%^&*()_+-=[]{};:,.<>?~", 0.25, 12.0),
		GlyphAppearances.Fade.new(),
	]
	add_child(field)

	grid = GlyphGrid.new()
	grid.name = "Grid"
	grid.font = f
	grid.font_size = font_size
	grid.cell_size = cell_size
	grid.position = CENTER
	grid.origin = -Vector2(float(columns) * cell_size.x, float(rows) * cell_size.y) * 0.5
	add_child(grid)

	_build()
	print("[glyph_lab] 网格 %dx%d 可见字符 %d" % [grid.columns(), grid.rows(), grid.glyph_count()])

func _build() -> void:
	var lines: Array = []
	for r in range(rows):
		var s := ""
		for c in range(columns):
			s += String.chr(65 + (r * 7 + c * 3) % 26)
		lines.append(s)
	grid.set_text(lines)
	grid.visible = true

func _burst() -> void:
	var n := grid.shatter(field, GlyphSeeders.Radial.new(240.0, 0.7, 900.0), {"origin": CENTER})
	_bursts += 1
	_burst_time = 0.0
	_frozen = false
	_fps_min = 9999
	_step_usec_max = 0
	print("[glyph_lab] burst#%d shattered=%d" % [_bursts, n])

func _process(delta: float) -> void:
	_t += delta
	var n := field.particle_count()
	if n > 0:
		_burst_time += delta
		if not _frozen and freeze_after > 0.0 and _burst_time >= freeze_after:
			_frozen = true
			field.set_process(false)     # 冻结棋局：粒子停在半空，便于截图取证
			print("[glyph_lab] frozen at burst#%d particles=%d step_usec=%d" % [_bursts, n, field.last_step_usec])
	if n > 0:
		_peak = maxi(_peak, n)
		_fps_min = mini(_fps_min, Engine.get_frames_per_second())
		_step_usec_max = maxi(_step_usec_max, field.last_step_usec)
		_report_accum += delta
		if _report_accum >= 1.0:
			_report_accum = 0.0
			print("[glyph_lab] live particles=%d fps=%d min_fps=%d step_usec_max=%d" % [
				n, Engine.get_frames_per_second(), _fps_min, _step_usec_max])

	match _phase:
		"hold":
			if _t >= 1.5:
				_phase = "live"
				_burst()
		"live":
			if n == 0:
				_phase = "gap"
				_t = 0.0
		"gap":
			if _t >= gap:
				if loops < 0 or _bursts < loops:
					_build()
					_phase = "live"
					_burst()
				else:
					_phase = "done"
					print("[glyph_lab] done bursts=%d peak=%d min_fps=%d" % [_bursts, _peak, _fps_min])