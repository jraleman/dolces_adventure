extends MultiMeshInstance3D

## Footstep dust, landing puffs, crumbs, feathers, sparkles and hearts
## (DESIGN §7.1).
##
## One fixed pool of billboards in a single draw call: bursts reuse the oldest
## slots, nothing is allocated per frame, and nothing casts a shadow. All of it
## is decoration, so reduced motion emits none.
##
## Hearts are what her lives are counted in, so they are thrown only when one is
## won or a stage is: a heart over every burger would promise a life that never
## came.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")

const POOL := 64
const DRAG := 2.5
## What a burst throws: one picture each on `Art.particle_sheet()`.
const PUFF := 0
const SPARKLE := 1
const HEART := 2
const SHAPES := 3
## How each of them falls, in metres per second squared: dust settles, sparkles
## hang in the air and hearts float away.
const GRAVITY: Array[float] = [2.2, 1.4, -1.1]
## Seconds of its own flight a sparkle or a heart starts out along, so a burst
## opens round her rather than over her face.
const HEAD_START := 0.10

var reduced_motion := false
var _positions := PackedVector3Array()
var _velocities := PackedVector3Array()
var _ages := PackedFloat32Array()
var _lifetimes := PackedFloat32Array()
var _sizes := PackedFloat32Array()
var _colors := PackedColorArray()
var _shapes := PackedInt32Array()
var _cursor := 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "PawParticles"
	_rng.seed = 7
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = puff
	multimesh.instance_count = POOL
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.albedo_texture = Art.particle_sheet()
	# This mode also turns each billboard and picks its picture, from the
	# instance's custom data.
	finish.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	finish.billboard_keep_scale = true
	finish.particles_anim_h_frames = SHAPES
	finish.particles_anim_v_frames = 1
	finish.particles_anim_loop = false
	material_override = finish
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_positions.resize(POOL)
	_velocities.resize(POOL)
	_ages.resize(POOL)
	_lifetimes.resize(POOL)
	_sizes.resize(POOL)
	_colors.resize(POOL)
	_shapes.resize(POOL)
	_lifetimes.fill(1.0)
	_ages.fill(1.0)
	clear()


## `count` of one shape at `at`, thrown out up to `speed` metres per second,
## rising by `rise`. Does nothing under reduced motion.
func burst(at: Vector3, count: int, color: Color, size: float, speed: float,
		rise := 0.6, lifetime := 0.5, shape := PUFF) -> void:
	if reduced_motion:
		return
	for index in count:
		var slot := _cursor
		_cursor = (_cursor + 1) % POOL
		var throw := _throw(shape, (index + _rng.randf_range(0.3, 0.7)) / count, speed, rise)
		_positions[slot] = at if shape == PUFF else at + throw * HEAD_START
		_velocities[slot] = throw
		_ages[slot] = 0.0
		_lifetimes[slot] = lifetime * _rng.randf_range(0.7, 1.0)
		_sizes[slot] = size * _rng.randf_range(0.7, 1.15)
		_colors[slot] = color
		_shapes[slot] = shape


## Which way one of a burst goes, `share` of the way through it. Dust scatters
## anyhow. Pictures must not cover each other, since a clump of hearts is not a
## heart: sparkles ring the spot and hearts fan out above it, evenly spaced in
## the plane the run is seen in.
func _throw(shape: int, share: float, speed: float, rise: float) -> Vector3:
	if shape == SPARKLE:
		var turn := share * TAU
		return Vector3(cos(turn) * speed, sin(turn) * speed + rise, 0)
	if shape == HEART:
		var across := share * 2.0 - 1.0
		return Vector3(across * speed, rise * (1.0 - 0.45 * absf(across)), 0)
	var angle := _rng.randf_range(0.0, TAU)
	return Vector3(cos(angle) * speed, rise * _rng.randf_range(0.5, 1.0),
		sin(angle) * speed * 0.5)


## Steps every live puff; spent ones shrink to nothing.
func advance(delta: float) -> void:
	if delta <= 0.0:
		return
	for slot in POOL:
		if _ages[slot] >= _lifetimes[slot]:
			continue
		_ages[slot] += delta
		var velocity := _velocities[slot]
		velocity.y -= GRAVITY[_shapes[slot]] * delta
		velocity *= maxf(0.0, 1.0 - DRAG * delta)
		_velocities[slot] = velocity
		_positions[slot] += velocity * delta
		_write(slot)


## Hides every puff, as a new run or reduced motion does.
func clear() -> void:
	for slot in POOL:
		_ages[slot] = _lifetimes[slot]
		_write(slot)


func live_count() -> int:
	var live := 0
	for slot in POOL:
		live += int(_ages[slot] < _lifetimes[slot])
	return live


func _write(slot: int) -> void:
	var played := clampf(_ages[slot] / _lifetimes[slot], 0.0, 1.0)
	var size := _sizes[slot] * (1.0 - 0.4 * played) if played < 1.0 else 0.0
	var turn := 0.0
	if _shapes[slot] != PUFF:
		# Pops open and sways as it goes, where dust only thins.
		size *= minf(1.0, 0.3 + played * 6.0)
		turn = sin(_ages[slot] * 5.0 + slot) * 0.35
	multimesh.set_instance_transform(slot,
		Transform3D(Basis.from_scale(Vector3.ONE * maxf(size, 0.0001)), _positions[slot]))
	multimesh.set_instance_custom_data(slot, Color(turn, 0.0, (_shapes[slot] + 0.5) / SHAPES, 0.0))
	var color := _colors[slot]
	color.a *= 1.0 - played if _shapes[slot] == PUFF else 1.0 - played * played
	multimesh.set_instance_color(slot, color)
