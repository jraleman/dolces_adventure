extends RefCounted

## Food and Lunchbox meshes, sculpted into one surface each.
##
## Centred on the origin so a pickup sits in the middle of its tile. Every
## biome serves its own flavour of the humble burger (DESIGN §5.3): hot dogs
## in the Park, tacos on Main Street, fries on the Pier and gold-wrapped
## burgers at the Night Market. They all count as burgers. A Big Burger is a
## bigger stack and the Golden Bone is a bone, so none relies on colour.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const State = preload("res://games/dolces_adventure/run_state.gd")
const ChunkLibrary = preload("res://games/dolces_adventure/chunk_library.gd")

const BUN := Color("dc9a48")
const BUN_TOP := Color("c97f35")
const CRUMB := Color("f3d9a4")
const PATTY := Art.PATTY
const TOMATO := Color("e2523c")
const LEAF := Color("7fc04e")
const GOLD := Color("f2c14e")
const FOIL := Color("fbdc7c")
const LUNCHBOX_LID := Color("f4f1ea")
const SAUSAGE := Color("c4553b")
const SHELL := Color("efb94f")
const FRY := Color("f7d264")

static var _cache: Dictionary[String, ArrayMesh] = {}
static var _boxes: Dictionary[bool, MeshBuilder] = {}


static func mesh_for(kind: String, biome: int = ChunkLibrary.Biome.BACKYARD) -> ArrayMesh:
	var key := kind if kind != State.BURGER else "%s_%d" % [kind, biome]
	if not _cache.has(key):
		match kind:
			State.BIG_BURGER:
				_cache[key] = _burger(1.35, true)
			State.GOLDEN_BONE:
				_cache[key] = _bone()
			_:
				_cache[key] = _flavour(biome)
	return _cache[key]


static func _flavour(biome: int) -> ArrayMesh:
	match biome:
		ChunkLibrary.Biome.PARK:
			return _hot_dog()
		ChunkLibrary.Biome.STREET:
			return _taco()
		ChunkLibrary.Biome.PIER:
			return _fries()
		ChunkLibrary.Biome.MARKET:
			return _burger(1.0, false, true)
	return _burger(1.0, false)


## Drawn at size 1 and scaled as it is written, so a Big Burger is the same
## recipe with a second patty.
static func _burger(scale: float, big: bool, wrapped := false) -> ArrayMesh:
	var mesh := MeshBuilder.new()
	var y := -0.165
	_disc(mesh, scale, y, 0.196, 0.066, BUN, 0.022, CRUMB)
	y += 0.062
	if big:
		_patty(mesh, scale, y)
		y += 0.052
		_cheese(mesh, scale, y)
		y += 0.014
	_leaf(mesh, scale, y + 0.004)
	y += 0.016
	_patty(mesh, scale, y)
	y += 0.052
	_cheese(mesh, scale, y)
	y += 0.012
	_disc(mesh, scale, y, 0.186, 0.022, TOMATO, 0.008, TOMATO.lightened(0.1))
	y += 0.020
	mesh.lathe(Vector3(0, y * scale, 0), _scaled([
		Vector2(0.0, 0.0), Vector2(0.186, 0.0), Vector2(0.204, 0.014), Vector2(0.205, 0.040),
		Vector2(0.188, 0.084), Vector2(0.146, 0.122), Vector2(0.080, 0.145), Vector2(0.0, 0.151),
	], scale), PackedColorArray([CRUMB, CRUMB, BUN, BUN.lerp(BUN_TOP, 0.4), BUN_TOP, BUN_TOP,
		BUN_TOP.lightened(0.05), BUN_TOP.lightened(0.05)]), 26)
	for seed_index in 17:
		var angle := seed_index * 2.4
		var out := sqrt((seed_index + 0.5) / 17.0) * 0.178
		var up := y + 0.004 + 0.153 * sqrt(maxf(0.0, 1.0 - pow(out / 0.207, 2.0)))
		mesh.ellipsoid(Vector3(cos(angle) * out, up, sin(angle) * out) * scale,
			Vector3(0.030, 0.017, 0.018) * scale, Color("fff0cc"), 8, Vector3(0, angle * 1.7, 0))
	if wrapped:
		_wrapper(mesh, scale)
	return mesh.finish()


static func _scaled(profile: Array[Vector2], scale: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in profile:
		result.append(point * scale)
	return result


## A puck with a rounded edge and a paler cut face.
static func _disc(
	mesh: MeshBuilder, scale: float, y: float, radius: float, height: float, color: Color,
	bevel: float, face: Color
) -> void:
	mesh.lathe(Vector3(0, y * scale, 0), _scaled([
		Vector2(0.0, 0.0), Vector2(radius - bevel, 0.0), Vector2(radius, bevel),
		Vector2(radius, height - bevel * 0.4), Vector2(radius - bevel * 0.4, height), Vector2(0.0, height),
	], scale), PackedColorArray([color.darkened(0.12), color.darkened(0.08), color, color, face, face]), 26)


static func _patty(mesh: MeshBuilder, scale: float, y: float) -> void:
	_disc(mesh, scale, y, 0.205, 0.054, PATTY, 0.020, PATTY.lightened(0.06))
	# A rough, seared edge.
	for crumb in 18:
		var angle := TAU * crumb / 18.0
		mesh.ellipsoid(Vector3(cos(angle) * 0.199, y + 0.026 + 0.008 * sin(crumb * 2.3),
			sin(angle) * 0.199) * scale, Vector3(0.048, 0.036, 0.048) * scale,
			PATTY.darkened(0.12 if crumb % 3 == 0 else 0.0), 6)


## A square slice, so its corners fold down over the round patty.
static func _cheese(mesh: MeshBuilder, scale: float, y: float) -> void:
	_disc(mesh, scale, y, 0.200, 0.014, Art.MUSTARD, 0.004, Art.MUSTARD.lightened(0.1))
	for corner in 4:
		var angle := PI / 4 + 0.5 + PI / 2 * corner
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-out.z, 0, out.x)
		var root := (out * 0.186 + Vector3(0, y + 0.012, 0)) * scale
		var tip := (out * 0.222 + Vector3(0, y - 0.036, 0)) * scale
		for lift: float in [0.0, 0.007]:
			var a := root - side * 0.085 * scale + out * lift * scale
			var b := root + side * 0.085 * scale + out * lift * scale
			var c := tip + out * lift * scale
			if lift > 0.0:
				mesh.triangle(b, a, c, Art.MUSTARD.lightened(0.04))
			else:
				mesh.triangle(a, b, c, Art.MUSTARD.darkened(0.15))


## A frilled lettuce leaf: one ring that waves up and down as it goes round.
static func _leaf(mesh: MeshBuilder, scale: float, y: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	const POINTS := 48
	for ring: Vector3 in [Vector3(0.0, 0.006, 0), Vector3(0.17, 0.008, 0.2), Vector3(0.232, 0.004, 1.0),
			Vector3(0.230, -0.006, 1.0), Vector3(0.17, -0.004, 0.2), Vector3(0.0, -0.004, 0)]:
		var row := PackedVector3Array()
		var tone := PackedColorArray()
		for point in POINTS:
			var angle := TAU * point / POINTS
			var wave := sin(angle * 9.0) * 0.016 * ring.z
			var radius := ring.x + cos(angle * 9.0 + 0.8) * 0.007 * ring.z
			row.append(Vector3(cos(angle) * radius, y + ring.y + wave, sin(angle) * radius) * scale)
			tone.append(LEAF.lightened(0.18 * ring.z * (0.5 + 0.5 * sin(angle * 9.0))) \
				.darkened(0.12 * (1.0 - ring.z)))
		rows.append(row)
		colors.append(tone)
	mesh.skin(rows, colors)


## The Night Market's burgers sit in crimped gold foil.
static func _wrapper(mesh: MeshBuilder, scale: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	const PLEATS := 14
	for ring: Vector3 in [Vector3(0.0, -0.176, 0), Vector3(0.200, -0.176, 0.3), Vector3(0.226, -0.10, 0.7),
			Vector3(0.246, -0.022, 1.0), Vector3(0.238, -0.022, 1.0), Vector3(0.216, -0.10, 0.7),
			Vector3(0.0, -0.150, 0)]:
		var row := PackedVector3Array()
		var tone := PackedColorArray()
		for point in PLEATS * 2:
			var angle := PI * point / PLEATS
			var out := 1.0 if point % 2 == 0 else -1.0
			var radius := ring.x + out * 0.010 * ring.z
			row.append(Vector3(cos(angle) * radius, ring.y + out * 0.014 * ring.z * ring.z,
				sin(angle) * radius) * scale)
			tone.append(FOIL if point % 2 == 0 else GOLD.darkened(0.08))
		rows.append(row)
		colors.append(tone)
	mesh.skin(rows, colors)


static func _hot_dog() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	# The bun is one roll split along the top: two plump sides and a hinge.
	for side: float in [-1.0, 1.0]:
		mesh.tube(PackedVector3Array([
			Vector3(-0.185, -0.035, 0.052 * side), Vector3(-0.09, -0.042, 0.062 * side),
			Vector3(0.09, -0.042, 0.062 * side), Vector3(0.185, -0.035, 0.052 * side),
		]), PackedVector2Array([Vector2(0.050, 0.034), Vector2(0.066, 0.042), Vector2(0.066, 0.042),
			Vector2(0.050, 0.034)]), PackedColorArray([BUN_TOP, BUN, BUN, BUN_TOP]), 14, 2)
	mesh.ellipsoid(Vector3(0, -0.078, 0), Vector3(0.40, 0.058, 0.13), BUN_TOP, 14)
	mesh.tube(PackedVector3Array([
		Vector3(-0.225, 0.034, 0), Vector3(-0.11, 0.016, 0), Vector3(0.11, 0.016, 0),
		Vector3(0.225, 0.034, 0),
	]), PackedVector2Array([Vector2(0.040, 0.040), Vector2(0.047, 0.047), Vector2(0.047, 0.047),
		Vector2(0.040, 0.040)]), PackedColorArray([SAUSAGE.darkened(0.12), SAUSAGE, SAUSAGE,
		SAUSAGE.darkened(0.12)]), 14)
	# Mustard, in the only shape mustard comes in.
	var squiggle := PackedVector3Array()
	for step in 19:
		var along := lerpf(-0.175, 0.175, step / 18.0)
		squiggle.append(Vector3(along, 0.064 + 0.9 * along * along * 0.45, sin(step * PI / 2.0) * 0.024))
	for step in squiggle.size() - 1:
		mesh.beam(squiggle[step], squiggle[step + 1], 0.017, Art.MUSTARD.lightened(0.08))
		mesh.ellipsoid(squiggle[step], Vector3.ONE * 0.021, Art.MUSTARD.lightened(0.08), 6)
	return mesh.finish()


## A half-moon shell, open side up, with the filling spilling out along the top.
static func _taco() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		var colors: Array[PackedColorArray] = []
		for step in 15:
			var angle := PI + PI * step / 14.0
			var rim := Vector2(cos(angle) * 0.225, sin(angle) * 0.205)
			var row := PackedVector3Array()
			var tone := PackedColorArray()
			for ring in 16:
				var round_about := TAU * ring / 16.0
				# From the open top edge, down to the fold, and back up outside.
				var down := 0.5 - 0.5 * cos(round_about)
				var out := 0.014 if ring > 8 else 0.0
				var spread := 0.078 * (1.0 - pow(down, 2.2)) + out
				row.append(Vector3(rim.x, 0.085 + rim.y * down, spread * side))
				var toast := smoothstep(0.82, 1.0, down) * 0.35
				tone.append(SHELL.lerp(BUN_TOP, toast))
			rows.append(row)
			colors.append(tone)
		mesh.skin(rows, colors)
	mesh.ellipsoid(Vector3(0, 0.030, 0), Vector3(0.36, 0.110, 0.120), PATTY, 14)
	for frill in 11:
		var along := lerpf(-0.170, 0.170, frill / 10.0)
		mesh.ellipsoid(Vector3(along, 0.090 + 0.014 * sin(frill * 1.9), 0.020 * sin(frill * 2.6)),
			Vector3(0.070, 0.050, 0.118), LEAF.lightened(0.10 * (frill % 3)), 8,
			Vector3(0.3 * sin(frill * 1.3), frill * 0.5, 0.4 * cos(frill * 2.0)))
	for cube in 6:
		mesh.rounded_box(Vector3(lerpf(-0.13, 0.13, cube / 5.0), 0.116 + 0.008 * (cube % 2),
			0.030 * (1 if cube % 2 == 0 else -1)), Vector3.ONE * 0.040, 0.008,
			TOMATO if cube % 2 == 0 else Art.MUSTARD.lightened(0.15), Vector3(0.4, cube * 1.1, 0.5))
	return mesh.finish()


## A striped carton, cut away at the front, with a proper handful of fries.
static func _fries() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	var red := Art.KETCHUP
	const STRIPES := 5
	for stripe in STRIPES:
		var left := float(stripe) / STRIPES
		var right := float(stripe + 1) / STRIPES
		for face: float in [-1.0, 1.0]:
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(left, 0), Vector2(right, 0), Vector2(right, 1), Vector2(left, 1)]:
				var wide := lerpf(0.080, 0.128, corner.y)
				# The front dips to a smile; the back stands tall.
				var across := corner.x * 2.0 - 1.0
				var rim := 0.030 + 0.045 * across * across if face > 0.0 else 0.105 - 0.030 * across * across
				corners.append(Vector3(across * wide, lerpf(-0.180, rim, corner.y),
					face * lerpf(0.050, 0.075, corner.y)))
			var color := red if stripe % 2 == 0 else Color("fff3dc")
			if face < 0.0:
				corners.reverse()
			mesh.quad(corners[0], corners[1], corners[2], corners[3], color)
			mesh.quad(corners[3], corners[2], corners[1], corners[0], color.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		var a := Vector3(0.080 * side, -0.180, 0.050)
		var b := Vector3(0.080 * side, -0.180, -0.050)
		var c := Vector3(0.128 * side, 0.075, -0.075)
		var d := Vector3(0.128 * side, 0.075, 0.075)
		mesh.quad(a, b, c, d, red.darkened(0.08))
		mesh.quad(d, c, b, a, red.darkened(0.08))
	mesh.box(Vector3(0, -0.178, 0), Vector3(0.160, 0.006, 0.100), red.darkened(0.2))
	for fry in 17:
		var column := float(fry % 6) - 2.5
		var row := float(fry / 6) - 1.0
		var tall := 0.215 + 0.055 * sin(fry * 2.7)
		mesh.rounded_box(Vector3(column * 0.029, 0.075 + 0.035 * sin(fry * 1.7) - row * 0.012,
			row * 0.036), Vector3(0.029, tall, 0.029), 0.006, FRY.darkened(0.05 * (fry % 3)),
			Vector3(row * 0.08, (fry % 3) * 0.2 - 0.2, -column * 0.075))
	return mesh.finish()


static func _bone() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	mesh.tube(PackedVector3Array([
		Vector3(-0.165, 0, 0), Vector3(-0.08, 0, 0), Vector3(0.08, 0, 0), Vector3(0.165, 0, 0),
	]), PackedVector2Array([Vector2(0.056, 0.048), Vector2(0.040, 0.040), Vector2(0.040, 0.040),
		Vector2(0.056, 0.048)]), PackedColorArray([GOLD]), 16)
	for end: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			mesh.ellipsoid(Vector3(0.176 * end, 0.047 * side, 0), Vector3(0.112, 0.108, 0.100),
				GOLD, 18)
	mesh.repaint(0, func(point: Vector3, _color: Color) -> Color:
		return GOLD.darkened(0.06).lerp(FOIL, smoothstep(-0.03, 0.07, point.y)))
	# Four-point glints say "gold" even to someone who cannot see that it is.
	for glint: Vector3 in [Vector3(0.095, 0.075, 0.055), Vector3(-0.185, 0.115, 0.045)]:
		for turn in 2:
			mesh.ellipsoid(glint, Vector3(0.013, 0.082, 0.013) if turn == 0 \
				else Vector3(0.082, 0.013, 0.013), Color("fffbe8"), 6)
	return mesh.finish()


## A full Lunchbox reads as a lunchbox: mustard body, white lid, latches, a
## handle and a paw print. An opened one is a dull, empty tin.
static func lunchbox(mesh: MeshBuilder, centre: Vector3, size: float, opened: bool) -> void:
	if not _boxes.has(opened):
		_boxes[opened] = _lunchbox_prefab(opened)
	mesh.stamp(_boxes[opened], Transform3D(Basis.from_scale(Vector3.ONE * size), centre))


static func _lunchbox_prefab(opened: bool) -> MeshBuilder:
	var box := MeshBuilder.new()
	if opened:
		var tin := Color("9c8a72")
		box.rounded_box(Vector3.ZERO, Vector3.ONE, 0.09, tin)
		box.box(Vector3(0, 0.08, 0.502), Vector3(0.90, 0.035, 0.012), tin.darkened(0.35))
		box.rounded_box(Vector3(0, -0.16, 0.500), Vector3(0.44, 0.30, 0.02), 0.009, tin.darkened(0.14))
		return box
	var body := Art.MUSTARD
	box.rounded_box(Vector3(0, -0.13, 0), Vector3(1.0, 0.74, 1.0), 0.10, body)
	box.rounded_box(Vector3(0, 0.33, 0), Vector3(1.03, 0.30, 1.03), 0.10, LUNCHBOX_LID)
	box.box(Vector3(0, 0.205, 0), Vector3(1.01, 0.045, 1.01), Art.KETCHUP)
	for side: float in [-1.0, 1.0]:
		box.rounded_box(Vector3(0.30 * side, 0.200, 0.515), Vector3(0.13, 0.17, 0.06), 0.025,
			Color("b9c3cd"))
	box.rounded_box(Vector3(0, 0.400, 0.535), Vector3(0.36, 0.075, 0.075), 0.034, Art.KETCHUP)
	for side: float in [-1.0, 1.0]:
		box.rounded_box(Vector3(0.15 * side, 0.365, 0.520), Vector3(0.060, 0.090, 0.060), 0.02,
			Art.KETCHUP.darkened(0.1))
	box.ellipsoid(Vector3(0, -0.195, 0.500), Vector3(0.250, 0.200, 0.030), Art.CREAM, 18)
	for toe: Vector2 in [Vector2(-0.150, -0.075), Vector2(-0.055, 0.000), Vector2(0.055, 0.000),
			Vector2(0.150, -0.075)]:
		box.ellipsoid(Vector3(toe.x, toe.y, 0.500), Vector3(0.088, 0.112, 0.030), Art.CREAM, 12)
	return box
