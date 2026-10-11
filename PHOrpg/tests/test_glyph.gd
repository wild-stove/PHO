@tool
extends McpTestSuite
## Glyph 层测试：粒子、三层运动、多网格破碎、扩展性。

class UpwardMotion extends GlyphMotion:
	func apply(p: GlyphParticle, dt: float, _ctx: Dictionary) -> void:
		p.pos.y -= 100.0 * dt

var field: GlyphField
var grid: GlyphGrid

func suite_name() -> String:
	return "glyph"

func setup() -> void:
	field = track(GlyphField.new()) as GlyphField
	grid = track(GlyphGrid.new()) as GlyphGrid

func teardown() -> void:
	field = null
	grid = null

# ---------------------------------------------------------------- 粒子

func test_particle_progress_and_delay() -> void:
	var p := GlyphParticle.new()
	p.lifetime = 2.0
	p.delay = 0.5
	p.age = 0.0
	assert_false(p.is_born(), "延迟未到不应出生")
	p.age = 0.5
	assert_true(p.is_born())
	p.age = 1.25
	assert_eq(p.progress(), 0.5)

# ---------------------------------------------------------------- 初态

func test_rand01_is_deterministic() -> void:
	var a := GlyphSeeder.rand01(12345, 7)
	assert_eq(a, GlyphSeeder.rand01(12345, 7), "同种子必须同结果")
	assert_true(a >= 0.0 and a < 1.0, "必须落在 [0,1)")
	assert_ne(a, GlyphSeeder.rand01(12345, 8), "不同 salt 应不同")

func test_radial_seeder_velocity_and_wavefront() -> void:
	var p := GlyphParticle.new()
	p.pos = Vector2(10, 0)
	p.home = Vector2(10, 0)
	p.seed_value = 1
	# jitter=0 保证速度确定；wave_speed=50 让延迟 = 距离 / 速度
	GlyphSeeders.Radial.new(100.0, 0.0, 50.0).seed(p, 0, 1, {"origin": Vector2.ZERO})
	assert_true(p.vel.x > 0.0, "应向外飞")
	assert_true(is_equal_approx(p.vel.length(), 100.0))
	assert_true(is_equal_approx(p.delay, 0.2), "10 像素 / 50 速度 = 0.2 秒波前延迟")

# ---------------------------------------------------------------- 运动层可叠加

func test_motion_blocks_compose() -> void:
	var p := GlyphParticle.new()
	p.vel = Vector2(100, 0)
	var ctx := {}
	GlyphMotions.Linear.new().apply(p, 1.0, ctx)
	assert_true(is_equal_approx(p.pos.x, 100.0), "Linear 应兑现初速度")
	var v0 := p.vel.x
	GlyphMotions.Drag.new(2.0).apply(p, 1.0, ctx)
	assert_true(p.vel.x < v0, "Drag 应衰减速度")

func test_seek_pulls_toward_target() -> void:
	var p := GlyphParticle.new()
	p.pos = Vector2(100, 0)
	p.home = Vector2.ZERO
	GlyphMotions.Seek.new(10.0).apply(p, 0.1, {"target": Vector2.ZERO})
	assert_true(p.vel.x < 0.0, "应被拉向目标")

# ---------------------------------------------------------------- 外观层

func test_scramble_replaces_glyph() -> void:
	var p := GlyphParticle.new()
	p.lifetime = 1.0
	p.age = 0.9
	p.ch = "A"
	p.seed_value = 42
	GlyphAppearances.Scramble.new("XYZ", 0.5, 100.0).apply(p, 0.5, {})
	assert_ne(p.ch, "A", "换字动画应改掉字符")
	assert_true("XYZ".contains(p.ch), "必须从池子里取")

# ---------------------------------------------------------------- 破碎 / 多网格

func test_grid_shatter_decomposes_into_particles() -> void:
	grid.set_text(["AB", "CD"])
	assert_eq(grid.glyph_count(), 4)
	var n := grid.shatter(field, GlyphSeeders.Still.new(0.0))
	assert_eq(n, 4)
	assert_eq(field.particle_count(), 4)
	assert_true(grid.is_shattered(), "破碎后网格应退场")

func test_unaligned_grids_shatter_to_world_positions() -> void:
	var g2 := track(GlyphGrid.new()) as GlyphGrid
	g2.set_text(["A"])
	g2.position = Vector2(100, 50)
	g2.rotation = PI / 2.0
	g2.scale = Vector2(2, 2)
	grid.set_text(["A"])

	grid.shatter(field, GlyphSeeders.Still.new(0.0))
	g2.shatter(field, GlyphSeeders.Still.new(0.0))
	assert_eq(field.particle_count(), 2)

	var ps = field.particles()
	var a: Vector2 = ps[0].pos
	var b: Vector2 = ps[1].pos
	assert_true(a.distance_to(Vector2.ZERO) < 0.01, "网格 A 的世界坐标")
	assert_true(b.distance_to(Vector2(100, 50)) < 0.01, "网格 B 经过平移+旋转+缩放后的世界坐标")

# ---------------------------------------------------------------- 扩展性（M1 验收口径）

func test_custom_motion_is_pluggable() -> void:
	field.motions.append(UpwardMotion.new())
	var p = field.acquire()
	p.pos = Vector2(0, 100)
	field.step(0.5)
	assert_true(p.pos.y < 100.0, "自定义 GlyphMotion 挂上即生效")
	assert_true(is_equal_approx(p.pos.y, 50.0))