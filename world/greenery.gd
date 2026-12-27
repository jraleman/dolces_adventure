extends RefCounted

## Trees, bushes and small garden things, shared by the props beside the run
## and the layers behind it. Each is a prefab with its base at the origin.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")

const LEAF := Color("69ab56")
const LEAF_LIGHT := Color("98cd70")
const LEAF_DARK := Color("4b8b50")
const BARK := Color("8a6450")
## Home ground, which the share card's cut of lawn has to match.
const TURF := Color("8ac660")
const SOIL := Color("b27a5c")

static var _prefabs: Dictionary[String, MeshBuilder] = {}


## Sunlit on top and cool underneath, so a crown has volume at any size.
static func _foliage(low: float, high: float, tint: Color) -> Callable:
	return func(point: Vector3) -> Color:
		var lit := smoothstep(low, high, point.y)
		return tint.darkened(0.24).lerp(tint, smoothstep(0.0, 0.5, lit)) \
			.lerp(tint.lightened(0.24), smoothstep(0.55, 1.0, lit))


## A round-crowned toy tree about 2.6 m tall. `variant` changes its shape and
## `tint` its season.
static func tree(variant: int, tint := LEAF) -> MeshBuilder:
	variant = posmod(variant, 6)
	var key := "tree_%d_%s" % [variant, tint.to_html()]
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	mesh.tube(PackedVector3Array([
		Vector3(0, -0.05, 0), Vector3(0.02, 0.12, 0), Vector3(-0.02, 0.60, 0),
		Vector3(0.03 if variant % 2 == 0 else -0.05, 1.30, 0),
	]), PackedVector2Array([Vector2(0.17, 0.17), Vector2(0.105, 0.105), Vector2(0.080, 0.080),
		Vector2(0.060, 0.060)]), PackedColorArray([BARK.darkened(0.15), BARK, BARK, BARK]), 10, 2)
	var paint := _foliage(1.0, 2.55, tint)
	match variant % 3:
		0:
			mesh.sculpt(Vector3(0, 1.75, 0), [
				[Vector3(0, 1.75, 0), Vector3(0.62, 0.62, 0.55)],
				[Vector3(-0.42, 1.48, 0.12), Vector3(0.40, 0.36, 0.36)],
				[Vector3(0.44, 1.55, 0.10), Vector3(0.40, 0.38, 0.36)],
				[Vector3(0.14, 2.18, 0.0), Vector3(0.40, 0.36, 0.36)],
			], 0.16, paint, 22, 16)
		1:
			mesh.sculpt(Vector3(0, 1.70, 0), [
				[Vector3(0, 1.45, 0), Vector3(0.66, 0.44, 0.55)],
				[Vector3(0.05, 1.90, 0), Vector3(0.50, 0.42, 0.45)],
				[Vector3(-0.04, 2.30, 0), Vector3(0.30, 0.32, 0.28)],
			], 0.12, paint, 22, 16)
		_:
			mesh.sculpt(Vector3(0, 1.70, 0), [
				[Vector3(-0.22, 1.62, 0), Vector3(0.52, 0.48, 0.48)],
				[Vector3(0.36, 1.78, 0.05), Vector3(0.46, 0.44, 0.42)],
				[Vector3(-0.10, 2.12, 0), Vector3(0.40, 0.36, 0.36)],
			], 0.12, paint, 22, 16)
	_prefabs[key] = mesh
	return mesh


## A fir, for skylines that need a different outline.
static func fir(tint := LEAF_DARK) -> MeshBuilder:
	var key := "fir_%s" % tint.to_html()
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	mesh.cylinder(Vector3(0, 0.2, 0), 0.09, 0.5, BARK, Vector3.ZERO, 8)
	for tier in 4:
		var y := 0.42 + tier * 0.46
		var radius := 0.66 - tier * 0.14
		mesh.lathe(Vector3(0, y, 0), PackedVector2Array([
			Vector2(0.0, 0.06), Vector2(radius * 0.8, 0.0), Vector2(radius, -0.02),
			Vector2(radius * 0.55, 0.30), Vector2(0.03, 0.72), Vector2(0.0, 0.73),
		]), PackedColorArray([tint.darkened(0.35), tint.darkened(0.3), tint.darkened(0.1), tint,
			tint.lightened(0.14), tint.lightened(0.14)]), 14)
	_prefabs[key] = mesh
	return mesh


## A clipped shrub about 0.55 m tall, plain or in flower.
static func bush(variant: int, tint := LEAF, flowers := Color.TRANSPARENT) -> MeshBuilder:
	variant = posmod(variant, 2)
	var key := "bush_%d_%s_%s" % [variant, tint.to_html(), flowers.to_html()]
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var lean := 0.10 if variant % 2 == 0 else -0.10
	mesh.sculpt(Vector3(0, 0.18, 0), [
		[Vector3(0, 0.20, 0), Vector3(0.34, 0.27, 0.27)],
		[Vector3(-0.27, 0.12, 0.03), Vector3(0.22, 0.19, 0.20)],
		[Vector3(0.28, 0.14, 0.03), Vector3(0.22, 0.20, 0.20)],
		[Vector3(lean, 0.36, 0), Vector3(0.20, 0.17, 0.18)],
	], 0.08, _foliage(0.0, 0.52, tint), 20, 14)
	if flowers.a > 0.0:
		for bloom in 9:
			var spin := bloom * 2.4
			var out := 0.10 + 0.24 * sqrt(bloom / 9.0)
			mesh.ellipsoid(Vector3(cos(spin) * out, 0.20 + 0.23 * sin(bloom * 1.7),
				0.20 + 0.05 * cos(bloom * 2.0)), Vector3.ONE * 0.07, flowers, 6)
	_prefabs[key] = mesh
	return mesh


## A terracotta pot of something cheerful.
static func flower_pot(variant: int) -> MeshBuilder:
	variant = posmod(variant, 4)
	var key := "pot_%d" % variant
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var clay := Color("d97f62")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.095, 0.0), Vector2(0.135, 0.19), Vector2(0.135, 0.19),
		Vector2(0.158, 0.19), Vector2(0.158, 0.25), Vector2(0.130, 0.25), Vector2(0.120, 0.215),
		Vector2(0.0, 0.215),
	]), PackedColorArray([clay.darkened(0.2), clay.darkened(0.2), clay, clay, clay.lightened(0.08),
		clay.lightened(0.08), clay, Color("4f3527"), Color("4f3527")]), 16)
	var petals: Color = [Color("f7c257"), Color("f29aa6"), Color("fdf8ec"), Color("b39be6")][variant % 4]
	for stem in 5:
		var angle := TAU * stem / 5.0 + variant
		var top := Vector3(cos(angle) * 0.115, 0.43 + 0.06 * sin(stem * 2.1), sin(angle) * 0.09)
		mesh.beam(Vector3(cos(angle) * 0.03, 0.2, sin(angle) * 0.03), top, 0.013, LEAF_DARK)
		mesh.ellipsoid(top * Vector3(0.7, 0.72, 0.7), Vector3(0.11, 0.03, 0.06), LEAF, 6,
			Vector3(0, -angle, 0.5))
		_blossom(mesh, top, 0.050, petals, Art.MUSTARD if variant % 4 != 0 else Color("8a5a3c"))
	_prefabs[key] = mesh
	return mesh


## Three tall sunflowers, faces to the camera.
static func sunflowers() -> MeshBuilder:
	if _prefabs.has("sunflowers"):
		return _prefabs["sunflowers"]
	var mesh := MeshBuilder.new()
	for stem in 3:
		var x := -0.26 + stem * 0.26
		var tall: float = [0.95, 1.25, 1.05][stem]
		mesh.tube(PackedVector3Array([Vector3(x, 0, 0), Vector3(x + 0.03, tall * 0.5, 0),
			Vector3(x, tall, 0)]), PackedVector2Array([Vector2(0.020, 0.020)]),
			PackedColorArray([LEAF_DARK]), 6, 2)
		for leaf: float in [-1.0, 1.0]:
			mesh.ellipsoid(Vector3(x + 0.09 * leaf, tall * (0.42 + 0.1 * leaf), 0.02),
				Vector3(0.19, 0.03, 0.10), LEAF, 8, Vector3(0.3, 0, 0.45 * leaf))
		_blossom(mesh, Vector3(x, tall, 0.04), 0.115, Color("f5bd3c"), Color("6b4630"), 11)
	_prefabs["sunflowers"] = mesh
	return mesh


## A round cut of the lawn she runs on, 0.84 m across with its turf at y = 0:
## what she sits on when she is having her picture taken.
static func lawn_plinth() -> MeshBuilder:
	if _prefabs.has("plinth"):
		return _prefabs["plinth"]
	var mesh := MeshBuilder.new()
	var turf := TURF
	var soil := SOIL
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, -0.12), Vector2(0.34, -0.12), Vector2(0.385, -0.10), Vector2(0.395, -0.035),
		Vector2(0.395, -0.035), Vector2(0.42, -0.035), Vector2(0.425, -0.012), Vector2(0.40, 0.0),
		Vector2(0.0, 0.0),
	]), PackedColorArray([soil.darkened(0.4), soil.darkened(0.35), soil.darkened(0.15), soil,
		turf.darkened(0.2), turf.darkened(0.16), turf, turf.lightened(0.08), turf.lightened(0.03)]), 48)
	const SCALLOPS := 30
	for scallop in SCALLOPS:
		var angle := TAU * scallop / SCALLOPS
		mesh.ellipsoid(Vector3(cos(angle) * 0.403, -0.035, sin(angle) * 0.403),
			Vector3(0.05, 0.045 + 0.02 * absf(sin(scallop * 2.1)), 0.095), turf.darkened(0.16), 8,
			Vector3(0, -angle, 0))
	for tuft in 26:
		var spin := tuft * 2.4
		var out := 0.27 + 0.11 * absf(sin(tuft * 1.9))
		mesh.cylinder(Vector3(cos(spin) * out, 0.018, sin(spin) * out), 0.006, 0.045,
			LEAF if tuft % 2 == 0 else LEAF_LIGHT, Vector3(0.3 * sin(spin), 0, -0.3 * cos(spin)), 4, 0.05)
	for bloom in 5:
		var spin := bloom * 1.35 + 0.5
		_blossom(mesh, Vector3(cos(spin) * 0.345, 0.035, sin(spin) * 0.345), 0.018,
			Color("fdf8ec") if bloom % 2 == 0 else Art.PETAL, Art.MUSTARD)
	_prefabs["plinth"] = mesh
	return mesh


static func _blossom(
	mesh: MeshBuilder, at: Vector3, radius: float, petals: Color, heart: Color, count := 6
) -> void:
	for petal in count:
		var turn := TAU * petal / count
		mesh.ellipsoid(at + Vector3(cos(turn), sin(turn), 0) * radius * 0.72,
			Vector3(radius * 0.95, radius * 0.62, radius * 0.30), petals, 6, Vector3(0, 0, turn))
	mesh.ellipsoid(at + Vector3(0, 0, radius * 0.12), Vector3(radius * 0.95, radius * 0.95, radius * 0.5),
		heart, 8)
