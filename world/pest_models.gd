extends RefCounted

## Pest meshes, sculpted into one vertex-coloured surface each.
##
## Original shapes sized to the hit boxes in `pests.gd`. Silhouette, not
## colour, tells them apart (DESIGN §4.3): the wide low pigeon with a beak,
## the narrow pointed gnome, the squirrel's big upright tail, the flat round
## robo-vac, the seagull's raised wings and the tall capped bottle. Each faces
## +x with its feet at the origin. They are toys with a temper: every one of
## them scowls, and none of them is frightening.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const Pests = preload("res://games/dolces_adventure/pests.gd")

const PIGEON_GREY := Color("8f97ab")
const PIGEON_PALE := Color("b9c0cf")
const PIGEON_DARK := Color("5b6176")
const PIGEON_NECK := Color("5f9a86")
const PIGEON_SHEEN := Color("9a78b0")
const BEAK := Color("e8a33f")
const GNOME_HAT := Color("cf4636")
const GNOME_COAT := Color("3f6fb0")
const BEARD := Color("f4efe4")
const SKIN := Color("f0bf9a")
const FUR := Color("a8653a")
const FUR_LIGHT := Color("d1925b")
const GULL_WHITE := Color("f6f5f0")
const GULL_GREY := Color("97a2b0")

static var _cache: Dictionary[String, ArrayMesh] = {}


## Creatures wear the collection's ink; bottles and appliances keep the finish of
## the other props, in both play and gallery.
static func finish_for(kind: String, prop_finish: StandardMaterial3D) -> Material:
	if kind not in [Pests.PIGEON, Pests.SQUIRREL, Pests.SEAGULL, Pests.GNOME]:
		return prop_finish
	return preload("res://scripts/miniature_detail.gd").ink()


static func mesh_for(kind: String) -> ArrayMesh:
	if not _cache.has(kind):
		match kind:
			Pests.PIGEON:
				_cache[kind] = _pigeon()
			Pests.SQUIRREL:
				_cache[kind] = _squirrel()
			Pests.ROBO_VAC:
				_cache[kind] = _robo_vac()
			Pests.SEAGULL:
				_cache[kind] = _seagull()
			Pests.HOT_SAUCE:
				_cache[kind] = _hot_sauce()
			Pests.SAUCE_DROP:
				_cache[kind] = _drop()
			_:
				_cache[kind] = _gnome()
	return _cache[kind]


## A cartoon eye on both sides of a head, with a heavy lid sloping to the beak.
static func _scowl(
	mesh: MeshBuilder, at: Vector3, size: float, lid: Color, white := Color("fbf8f0")
) -> void:
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(at.x, at.y, at.z * side)
		mesh.ellipsoid(eye, Vector3(size, size, size * 0.62), white, 14, Vector3(0, -0.5 * side, 0))
		mesh.ellipsoid(eye + Vector3(size * 0.20, -size * 0.06, size * 0.20 * side),
			Vector3(size * 0.48, size * 0.52, size * 0.42), Art.INK, 10)
		mesh.ellipsoid(eye + Vector3(size * 0.32, size * 0.06, size * 0.38 * side),
			Vector3.ONE * size * 0.15, Color.WHITE, 6)
		mesh.ellipsoid(eye + Vector3(size * 0.05, size * 0.36, size * 0.04 * side),
			Vector3(size * 1.24, size * 0.44, size * 0.86), lid, 12,
			Vector3(0, -0.5 * side, -0.42))


static func _pigeon() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	mesh.sculpt(Vector3(0.02, 0.23, 0), [
		[Vector3(0.05, 0.21, 0), Vector3(0.155, 0.135, 0.135)],
		[Vector3(-0.11, 0.22, 0), Vector3(0.150, 0.090, 0.110)],
		[Vector3(0.15, 0.31, 0), Vector3(0.070, 0.100, 0.075)],
		[Vector3(0.18, 0.395, 0), Vector3(0.082, 0.076, 0.076)],
	], 0.07, func(point: Vector3) -> Color:
		var neck := smoothstep(0.25, 0.30, point.y) * smoothstep(0.385, 0.34, point.y) \
			* smoothstep(0.06, 0.12, point.x)
		var sheen := PIGEON_NECK.lerp(PIGEON_SHEEN, smoothstep(0.32, 0.27, point.y))
		var breast := smoothstep(0.20, 0.11, point.y) * 0.8
		return PIGEON_GREY.lerp(PIGEON_PALE, breast).lerp(sheen, neck), 28, 22)
	# Fanned tail and folded wings with the two dark bars of a city pigeon.
	for feather: float in [-1.0, 0.0, 1.0]:
		mesh.ellipsoid(Vector3(-0.27, 0.245, feather * 0.045), Vector3(0.20, 0.026, 0.075),
			PIGEON_DARK if feather == 0.0 else PIGEON_GREY.darkened(0.18), 10,
			Vector3(0, feather * 0.22, -0.16))
	for side: float in [-1.0, 1.0]:
		var wing := mesh.mark()
		mesh.ellipsoid(Vector3(-0.045, 0.245, 0.118 * side), Vector3(0.30, 0.150, 0.062),
			PIGEON_GREY.lightened(0.08), 36, Vector3(0.12 * side, 0.10 * side, -0.14))
		mesh.repaint(wing, func(point: Vector3, color: Color) -> Color:
			var along := point.x - point.y * 0.35
			var bars := maxf(smoothstep(0.013, 0.007, absf(along + 0.185)),
				smoothstep(0.013, 0.007, absf(along + 0.235)))
			return color.lerp(PIGEON_DARK, bars))
		var foot := Vector3(0.015, 0.0, 0.058 * side)
		mesh.cylinder(foot + Vector3(0, 0.055, 0), 0.012, 0.11, BEAK.darkened(0.12), Vector3.ZERO, 8)
		for toe: float in [-0.5, 0.0, 0.5]:
			mesh.ellipsoid(foot + Vector3(0.028, 0.009, toe * 0.045), Vector3(0.062, 0.017, 0.017),
				BEAK.darkened(0.12), 8, Vector3(0, -toe * 0.9, 0))
	mesh.cylinder(Vector3(0.283, 0.385, 0), 0.026, 0.085, BEAK, Vector3(0, 0, -PI / 2 - 0.16), 12, 0.12)
	mesh.ellipsoid(Vector3(0.252, 0.405, 0), Vector3(0.036, 0.024, 0.044), Color("e9e4da"), 10)
	_scowl(mesh, Vector3(0.212, 0.418, 0.056), 0.062, PIGEON_GREY.darkened(0.14))
	return mesh.finish()


static func _gnome() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	var coat := GNOME_COAT
	# Boots, coat and belt, all wider than the head: a stubborn little skittle.
	for side: float in [-1.0, 1.0]:
		mesh.ellipsoid(Vector3(0.045, 0.035, 0.070 * side), Vector3(0.185, 0.085, 0.105),
			Color("5b3f2e"), 12)
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.045), Vector2(0.155, 0.045), Vector2(0.172, 0.075), Vector2(0.170, 0.130),
		Vector2(0.158, 0.165), Vector2(0.158, 0.165), Vector2(0.162, 0.170), Vector2(0.158, 0.200),
		Vector2(0.153, 0.205), Vector2(0.153, 0.205), Vector2(0.135, 0.280), Vector2(0.095, 0.340),
		Vector2(0.0, 0.360),
	]), PackedColorArray([
		coat.darkened(0.3), coat.darkened(0.25), coat, coat, coat, Art.INK, Art.INK, Art.INK, Art.INK,
		coat, coat.lightened(0.08), coat.lightened(0.08), coat,
	]), 24)
	mesh.rounded_box(Vector3(0.160, 0.185, 0), Vector3(0.018, 0.048, 0.056), 0.008, Art.MUSTARD)
	for side: float in [-1.0, 1.0]:
		mesh.tube(PackedVector3Array([
			Vector3(0.0, 0.290, 0.112 * side), Vector3(0.045, 0.225, 0.146 * side),
			Vector3(0.105, 0.212, 0.130 * side),
		]), PackedVector2Array([Vector2(0.040, 0.034), Vector2(0.036, 0.032), Vector2(0.030, 0.028)]),
			PackedColorArray([coat.lightened(0.05)]), 10)
		mesh.ellipsoid(Vector3(0.128, 0.214, 0.122 * side), Vector3.ONE * 0.056, SKIN, 10)
	mesh.ellipsoid(Vector3(0.012, 0.395, 0), Vector3(0.205, 0.190, 0.200), SKIN, 18)
	# One full beard with a curled point, moustache on top.
	mesh.sculpt(Vector3(0.075, 0.310, 0), [
		[Vector3(0.070, 0.335, 0), Vector3(0.062, 0.062, 0.092)],
		[Vector3(0.092, 0.270, 0), Vector3(0.050, 0.075, 0.066)],
		[Vector3(0.112, 0.205, 0), Vector3(0.032, 0.050, 0.030)],
		[Vector3(0.010, 0.375, 0.088), Vector3(0.050, 0.052, 0.022)],
	], 0.05, func(point: Vector3) -> Color:
		return BEARD.darkened(0.10 * (0.5 + 0.5 * sin(point.z * 170.0))), 22, 16)
	for side: float in [-1.0, 1.0]:
		mesh.ellipsoid(Vector3(0.128, 0.352, 0.036 * side), Vector3(0.036, 0.032, 0.076),
			BEARD, 10, Vector3(0.35 * side, 0, 0))
		mesh.ellipsoid(Vector3(0.006, 0.400, 0.100 * side), Vector3(0.044, 0.056, 0.026), SKIN, 8)
	mesh.ellipsoid(Vector3(0.134, 0.386, 0), Vector3(0.058, 0.054, 0.058), Color("e58d73"), 12)
	_scowl(mesh, Vector3(0.096, 0.420, 0.044), 0.046, BEARD)
	# The pointed hat is why a gnome can't be stomped; it has to read at a glance.
	mesh.lathe(Vector3(0.0, 0.440, 0), PackedVector2Array([
		Vector2(0.0, -0.012), Vector2(0.128, -0.018), Vector2(0.142, -0.002), Vector2(0.132, 0.020),
		Vector2(0.112, 0.075), Vector2(0.080, 0.165), Vector2(0.046, 0.250), Vector2(0.018, 0.318),
		Vector2(0.0, 0.345),
	]), PackedColorArray([
		GNOME_HAT.darkened(0.3), GNOME_HAT.darkened(0.25), GNOME_HAT.darkened(0.12), GNOME_HAT,
		GNOME_HAT, GNOME_HAT, GNOME_HAT.lightened(0.05), GNOME_HAT.lightened(0.10),
		GNOME_HAT.lightened(0.10),
	]), 24)
	return mesh.finish()


static func _squirrel() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	mesh.sculpt(Vector3(0.01, 0.17, 0), [
		[Vector3(-0.045, 0.125, 0), Vector3(0.105, 0.105, 0.095)],
		[Vector3(0.055, 0.180, 0), Vector3(0.080, 0.095, 0.074)],
		[Vector3(0.130, 0.270, 0), Vector3(0.078, 0.070, 0.070)],
		[Vector3(0.195, 0.250, 0), Vector3(0.042, 0.035, 0.040)],
	], 0.06, func(point: Vector3) -> Color:
		var bib := smoothstep(0.045, 0.105, point.x) * smoothstep(0.235, 0.18, point.y)
		var cheek := smoothstep(0.155, 0.190, point.x) * smoothstep(0.275, 0.245, point.y)
		return FUR.lerp(Color("f3dcbd"), maxf(bib, cheek)), 26, 22)
	# The big bushy tail, curled up over its back, is the squirrel's silhouette.
	mesh.tube(PackedVector3Array([
		Vector3(-0.105, 0.075, 0), Vector3(-0.190, 0.120, 0), Vector3(-0.222, 0.230, 0),
		Vector3(-0.185, 0.355, 0), Vector3(-0.115, 0.435, 0), Vector3(-0.150, 0.500, 0),
	]), PackedVector2Array([
		Vector2(0.030, 0.030), Vector2(0.062, 0.052), Vector2(0.088, 0.070), Vector2(0.098, 0.076),
		Vector2(0.080, 0.064), Vector2(0.030, 0.030),
	]), PackedColorArray([FUR, FUR, FUR_LIGHT, FUR_LIGHT, FUR_LIGHT.lightened(0.18),
		FUR_LIGHT.lightened(0.28)]), 16)
	for side: float in [-1.0, 1.0]:
		mesh.ellipsoid(Vector3(-0.045, 0.085, 0.078 * side), Vector3(0.150, 0.150, 0.070), FUR, 14)
		mesh.ellipsoid(Vector3(0.015, 0.020, 0.075 * side), Vector3(0.150, 0.040, 0.056),
			FUR.darkened(0.15), 10)
		# Little fists up, spoiling for a fight.
		mesh.tube(PackedVector3Array([
			Vector3(0.080, 0.200, 0.055 * side), Vector3(0.130, 0.160, 0.066 * side),
			Vector3(0.170, 0.182, 0.054 * side),
		]), PackedVector2Array([Vector2(0.026, 0.024), Vector2(0.020, 0.020), Vector2(0.021, 0.021)]),
			PackedColorArray([FUR]), 10)
		mesh.ellipsoid(Vector3(0.108, 0.352, 0.043 * side), Vector3(0.042, 0.088, 0.032),
			FUR.darkened(0.12), 10, Vector3(0.18 * side, 0, 0.12))
		mesh.ellipsoid(Vector3(0.118, 0.350, 0.049 * side), Vector3(0.022, 0.056, 0.022),
			Color("e2a98a"), 8, Vector3(0.18 * side, 0, 0.12))
	mesh.ellipsoid(Vector3(0.236, 0.264, 0), Vector3(0.028, 0.024, 0.032), Art.INK, 10)
	mesh.box(Vector3(0.226, 0.218, 0), Vector3(0.010, 0.026, 0.026), Color("fbf6ea"))
	_scowl(mesh, Vector3(0.178, 0.296, 0.047), 0.054, FUR.darkened(0.12))
	return mesh.finish()


static func _robo_vac() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	var shell := Color("4b5468")
	var deck := Color("c9d2de")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.030), Vector2(0.405, 0.030), Vector2(0.432, 0.050), Vector2(0.440, 0.085),
		Vector2(0.440, 0.085), Vector2(0.446, 0.090), Vector2(0.446, 0.108), Vector2(0.440, 0.113),
		Vector2(0.440, 0.113), Vector2(0.432, 0.155), Vector2(0.405, 0.180), Vector2(0.360, 0.188),
		Vector2(0.360, 0.188), Vector2(0.345, 0.196), Vector2(0.120, 0.206), Vector2(0.0, 0.207),
	]), PackedColorArray([
		Art.INK, Art.INK, shell, shell, Color("ff8f5a"), Color("ff8f5a"), Color("ff8f5a"),
		Color("ff8f5a"), shell, shell, shell.lightened(0.12), shell.lightened(0.12), deck, deck, deck,
		deck,
	]), 36)
	# Lidar turret, its glowing eye slit and a scuffed bumper: grumpy furniture.
	mesh.lathe(Vector3(-0.055, 0.200, 0), PackedVector2Array([
		Vector2(0.112, 0.0), Vector2(0.112, 0.046), Vector2(0.100, 0.058), Vector2(0.0, 0.062),
	]), PackedColorArray([shell, shell, shell.lightened(0.15), shell.lightened(0.15)]), 24)
	mesh.torus(Vector3(-0.055, 0.262, 0), 0.050, 0.064, Color("ff8f5a"))
	mesh.rounded_box(Vector3(0.405, 0.112, 0), Vector3(0.110, 0.086, 0.440), 0.030, Color("2b3040"))
	for side: float in [-1.0, 1.0]:
		# Eyes wrap round to its flanks: a run sees it side on.
		for eye: float in [0.22, 0.95]:
			mesh.rounded_box(Vector3(cos(eye) * 0.452, 0.128, sin(eye) * 0.452 * side),
				Vector3(0.026, 0.040, 0.105), 0.010, Color("8ff0ff"),
				Vector3(0.34 * side, -eye * side, 0))
		mesh.cylinder(Vector3(-0.08, 0.040, 0.330 * side), 0.045, 0.045, Art.INK,
			Vector3(PI / 2, 0, 0), 14)
		mesh.ellipsoid(Vector3(0.200, 0.205, 0.120 * side), Vector3(0.060, 0.016, 0.060),
			Color("8ff0ff") if side > 0.0 else Color("ff8f5a"), 12)
		# Side brushes, splayed out from under the bumper.
		var hub := Vector3(0.285, 0.030, 0.265 * side)
		mesh.cylinder(hub, 0.040, 0.030, Color("8b93a3"), Vector3.ZERO, 10)
		for bristle in 5:
			var angle := side * (0.20 + bristle * 0.30)
			mesh.beam(hub, hub + Vector3(cos(angle), -0.10, sin(angle)) * 0.150, 0.010,
				Color("8b93a3"))
	return mesh.finish()


static func _seagull() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	mesh.sculpt(Vector3(0.03, 0.22, 0), [
		[Vector3(0.0, 0.200, 0), Vector3(0.200, 0.092, 0.092)],
		[Vector3(0.130, 0.225, 0), Vector3(0.105, 0.088, 0.080)],
		[Vector3(0.235, 0.282, 0), Vector3(0.074, 0.070, 0.068)],
		[Vector3(-0.190, 0.215, 0), Vector3(0.090, 0.034, 0.058)],
	], 0.06, func(point: Vector3) -> Color:
		var back := smoothstep(0.235, 0.275, point.y) * smoothstep(0.10, 0.02, point.x)
		var tip := smoothstep(-0.215, -0.250, point.x)
		return GULL_WHITE.lerp(GULL_GREY, back).lerp(Color("3c3f45"), tip), 28, 20)
	# Wings raised and swept back, so it reads as flying even when still.
	for side: float in [-1.0, 1.0]:
		_gull_wing(mesh, side)
		mesh.ellipsoid(Vector3(-0.055, 0.105, 0.036 * side), Vector3(0.110, 0.026, 0.030),
			BEAK, 8, Vector3(0, 0, -0.25))
		mesh.ellipsoid(Vector3(-0.118, 0.120, 0.036 * side), Vector3(0.066, 0.014, 0.052), BEAK, 8)
	mesh.tube(PackedVector3Array([
		Vector3(0.285, 0.278, 0), Vector3(0.345, 0.272, 0), Vector3(0.378, 0.246, 0),
	]), PackedVector2Array([Vector2(0.028, 0.026), Vector2(0.021, 0.019), Vector2(0.008, 0.008)]),
		PackedColorArray([BEAK, BEAK, Art.KETCHUP]), 12)
	_scowl(mesh, Vector3(0.262, 0.305, 0.049), 0.052, GULL_GREY)
	return mesh.finish()


## A broad arm to the wrist and a black-tipped hand swept behind it.
static func _gull_wing(mesh: MeshBuilder, side: float) -> void:
	var ribs: Array[Array] = [
		# Leading edge, trailing edge, thickness, colour.
		[Vector3(0.105, 0.250, 0.050), Vector3(-0.115, 0.240, 0.050), 0.034, GULL_GREY],
		[Vector3(0.115, 0.330, 0.150), Vector3(-0.110, 0.300, 0.155), 0.030, GULL_GREY],
		[Vector3(0.070, 0.415, 0.265), Vector3(-0.130, 0.380, 0.262), 0.022, GULL_GREY],
		[Vector3(-0.050, 0.462, 0.355), Vector3(-0.195, 0.440, 0.345), 0.014, GULL_WHITE],
		[Vector3(-0.140, 0.485, 0.410), Vector3(-0.235, 0.474, 0.398), 0.009, Color("33363d")],
		[Vector3(-0.232, 0.498, 0.450), Vector3(-0.252, 0.496, 0.446), 0.004, Color("33363d")],
	]
	var rows: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for index in range(-1, ribs.size() + 1):
		var rib := ribs[clampi(index, 0, ribs.size() - 1)]
		var lead: Vector3 = rib[0] * Vector3(1, 1, side)
		var trail: Vector3 = rib[1] * Vector3(1, 1, side)
		var closed := index < 0 or index == ribs.size()
		var row := PackedVector3Array()
		var tone := PackedColorArray()
		for segment in 12:
			var angle := TAU * segment / 12.0
			var chord := 0.5 - 0.5 * cos(angle)
			var point := lead.lerp(trail, chord)
			point.y += sin(angle) * float(rib[2]) * 0.5 * (1.0 - chord * 0.6)
			row.append((lead + trail) * 0.5 if closed else point)
			var edge := smoothstep(0.70, 0.88, chord)
			tone.append((rib[3] as Color).lerp(GULL_WHITE, edge if index < 3 else 0.0))
		rows.append(row)
		colors.append(tone)
	mesh.skin(rows, colors)


static func _hot_sauce() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	var glass := Color("dd4a30")
	var dark := glass.darkened(0.22)
	var label := Color("fbe8bd")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.140, 0.0), Vector2(0.162, 0.018), Vector2(0.166, 0.090),
		Vector2(0.166, 0.090), Vector2(0.170, 0.094), Vector2(0.170, 0.318), Vector2(0.166, 0.322),
		Vector2(0.166, 0.322), Vector2(0.164, 0.365), Vector2(0.140, 0.420), Vector2(0.088, 0.462),
		Vector2(0.066, 0.500), Vector2(0.064, 0.560), Vector2(0.0, 0.560),
	]), PackedColorArray([
		dark, dark, glass, glass, label, label, label, label, glass, glass, glass.lightened(0.10),
		glass.lightened(0.10), glass, glass, glass,
	]), 28)
	# A ridged cap with a pour spout: the thing that pops when she lands on it.
	mesh.lathe(Vector3(0, 0.545, 0), PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.078, 0.0), Vector2(0.080, 0.012), Vector2(0.074, 0.072),
		Vector2(0.060, 0.084), Vector2(0.026, 0.090), Vector2(0.020, 0.125), Vector2(0.0, 0.130),
	]), PackedColorArray([Color("4f8f3e")]), 20)
	for ridge in 12:
		var angle := TAU * ridge / 12.0
		mesh.ellipsoid(Vector3(cos(angle) * 0.077, 0.580, sin(angle) * 0.077),
			Vector3(0.014, 0.058, 0.014), Color("447d36"), 6)
	mesh.ellipsoid(Vector3(0.026, 0.440, 0.112), Vector3(0.030, 0.080, 0.022),
		Color("ffd9cc"), 8, Vector3(-0.6, 0.2, 0))
	# The label is its face: scowl, gritted teeth and a chilli moustache.
	for side: float in [-1.0, 1.0]:
		var turn := -0.62 * side
		var face := Basis(Vector3.UP, turn)
		mesh.ellipsoid(face * Vector3(0.166, 0.245, 0), Vector3(0.026, 0.064, 0.058),
			Color.WHITE, 12, Vector3(0, turn, 0))
		mesh.ellipsoid(face * Vector3(0.178, 0.238, 0.006 * side), Vector3(0.018, 0.036, 0.030),
			Art.INK, 10, Vector3(0, turn, 0))
		mesh.beam(face * Vector3(0.182, 0.302, 0.042 * side),
			face * Vector3(0.186, 0.268, -0.036 * side), 0.018, Art.INK)
		mesh.tube(PackedVector3Array([
			Vector3(0.176, 0.176, 0.012 * side), Vector3(0.170, 0.166, 0.050 * side),
			Vector3(0.150, 0.186, 0.092 * side),
		]), PackedVector2Array([Vector2(0.016, 0.018), Vector2(0.014, 0.018), Vector2(0.005, 0.006)]),
			PackedColorArray([Color("b3331f")]), 8)
	mesh.rounded_box(Vector3(0.166, 0.128, 0), Vector3(0.020, 0.030, 0.076), 0.006, Color("fffaf0"))
	for tooth in 3:
		mesh.box(Vector3(0.177, 0.128, (tooth - 1) * 0.022), Vector3(0.003, 0.030, 0.003), Art.INK)
	return mesh.finish()


static func _drop() -> ArrayMesh:
	var mesh := MeshBuilder.new()
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.058, 0.010), Vector2(0.098, 0.048), Vector2(0.108, 0.092),
		Vector2(0.092, 0.140), Vector2(0.052, 0.198), Vector2(0.018, 0.246), Vector2(0.0, 0.268),
	]), PackedColorArray([Art.KETCHUP.darkened(0.15), Art.KETCHUP.darkened(0.1), Art.KETCHUP,
		Art.KETCHUP, Art.KETCHUP.lightened(0.05), Art.KETCHUP.lightened(0.12),
		Art.KETCHUP.lightened(0.2)]), 18)
	mesh.ellipsoid(Vector3(0.036, 0.130, 0.076), Vector3(0.030, 0.050, 0.022),
		Color("ffd0c4"), 8, Vector3(-0.3, 0, 0.2))
	return mesh.finish()
