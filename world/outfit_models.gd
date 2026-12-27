extends RefCounted

## The store's cosmetics as meshes, sculpted with the same tools as Dolce
## (DESIGN §9.2).
##
## Every colour comes from the item's own entry in the options file, so the
## swatch on a store card and the thing she wears can never disagree. Hats
## are built for the head pivot; harnesses, collars, bandanas and capes for the
## collar socket, and cut to the clay of her body (`DolceParts.on_torso()`), so
## a change to her shape refits the wardrobe with it.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const DolceParts = preload("res://games/dolces_adventure/world/dolce_parts.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const Options = preload("res://games/dolces_adventure/dolces_adventure_options.gd")

## Where a hat sits on the head pivot, in metres: the crown of her skull,
## tipped back with it. Hats are drawn small and let out to fit her.
const HAT_AT := Vector3(0.036, 0.171, 0.0)
const HAT_TILT := Vector3(0, 0, -0.08)
const HAT_FIT := 1.30
## The ring a collar lies on: round the root of her neck, down to her throat.
const NECK := DolceParts.COLLAR_AT
const NECK_TILT := -0.85
## The ring a harness closes on, behind her front legs.
const GIRTH := Vector3(0.008, -0.002, 0.0)
const GIRTH_TILT := -PI / 2.0
const GOLD := Color("e9bd57")

static var _cache: Dictionary[String, ArrayMesh] = {}


static func item(id: String) -> Dictionary:
	for entry: Dictionary in Options.STORE_ITEMS:
		if entry["id"] == id:
			return entry
	return {}


static func color_of(id: String, fallback := Art.PINK) -> Color:
	return item(id).get("color", fallback)


# --------------------------------------------------------------------------
# Harness and collars
# --------------------------------------------------------------------------


## What `id` puts round her: the pink harness, or a collar with a buckle, a
## little bun-shaped tag at her throat, and studs on the spiked one. The harness
## makes room for `neck_id`: its bow gives way to a bandana's knot, and its
## hearts to a cape.
static func collar_mesh(id: String, neck_id := "") -> ArrayMesh:
	var harness := id == Options.HARNESS_PINK
	var bow := harness and neck_id.is_empty()
	var hearts := harness and neck_id != Options.CAPE_HERO
	var key := "collar_%s_%s_%s" % [id, bow, hearts]
	if not _cache.has(key):
		var mesh := MeshBuilder.new()
		if harness:
			_harness(mesh, color_of(id), bow, hearts)
		else:
			_collar(mesh, id, color_of(id))
		_cache[key] = mesh.finish()
	return _cache[key]


static func _collar(mesh: MeshBuilder, id: String, colour: Color) -> void:
	_band(mesh, colour, 0.0125, 0.0075)
	var throat := _on_neck(0.0, 0.006)
	mesh.torus(throat + Vector3(0.003, -0.005, 0), 0.005, 0.0090, GOLD, Vector3(PI / 2, 0, 0),
		Vector3.ONE, 14)
	mesh.ellipsoid(throat + Vector3(0.006, -0.021, 0), Vector3(0.018, 0.016, 0.030),
		Color("e0a04e"), 12)
	mesh.ellipsoid(throat + Vector3(0.006, -0.028, 0), Vector3(0.020, 0.007, 0.032),
		Color("7a4a2c"), 12)
	mesh.ellipsoid(throat + Vector3(0.006, -0.033, 0), Vector3(0.017, 0.009, 0.029),
		Color("d08f42"), 12)
	var slant := Basis(Vector3.BACK, NECK_TILT)
	if id == Options.COLLAR_SPIKED:
		for spike in 11:
			var angle := TAU * (spike + 0.5) / 11.0
			var outward := slant * Vector3(cos(angle), 0.0, sin(angle))
			mesh.cylinder(_on_neck(angle, 0.014), 0.0095, 0.020, Color("d9dde3"),
				Basis(Quaternion(Vector3.UP, outward)).get_euler(), 10, 0.05)
	elif id == Options.COLLAR_GOLD:
		for link in 18:
			mesh.ellipsoid(_on_neck(TAU * link / 18.0, 0.007), Vector3.ONE * 0.016,
				colour.lightened(0.25), 8)
	else:
		mesh.rounded_box(_on_neck(PI * 0.5, 0.006), Vector3(0.020, 0.023, 0.007), 0.003, GOLD,
			slant.get_euler())


## A soft step-in vest: from the ring of a collar to a strap behind her front
## legs, piped along both edges, with a heart on each side, a heart tag at her
## throat and a bow on her back.
static func _harness(mesh: MeshBuilder, colour: Color, bow: bool, hearts: bool) -> void:
	var piping := Art.BLOSSOM
	const PIPE := 0.10
	var cut: Array = [
		[0.0, -0.002, piping.darkened(0.2)], [0.0, 0.0065, piping], [PIPE * 0.5, 0.0095, piping],
		[PIPE, 0.0065, piping], [PIPE, 0.0065, colour],
	]
	for step in range(1, 8):
		cut.append([lerpf(PIPE, 1.0 - PIPE, step / 8.0), 0.0070, colour])
	cut.append_array([
		[1.0 - PIPE, 0.0065, colour], [1.0 - PIPE, 0.0065, piping], [1.0 - PIPE * 0.5, 0.0095, piping],
		[1.0, 0.0065, piping], [1.0, -0.002, piping.darkened(0.2)],
	])
	const AROUND := 44
	var rows: Array[PackedVector3Array] = []
	var paint: Array[PackedColorArray] = []
	for edge: Array in cut:
		var ring := PackedVector3Array()
		var tone := PackedColorArray()
		for segment in AROUND:
			ring.append(_on_vest(edge[0], TAU * segment / AROUND, edge[1]))
			tone.append(edge[2])
		rows.append(ring)
		paint.append(tone)
	mesh.skin(rows, paint)
	for side: float in [1.0, -1.0] if hearts else []:
		var flank := _on_vest(0.56, PI * 0.56 * side, 0.0075)
		var heart := MeshBuilder.new()
		_heart(heart, 0.034, 0.006, Art.CREAM)
		mesh.stamp(heart, Transform3D(Basis.from_euler(Vector3(-0.22 * side, 0, -0.12)), flank))
	var throat := _on_vest(0.0, 0.0, 0.006)
	mesh.torus(throat + Vector3(0.003, -0.004, 0), 0.0050, 0.0090, GOLD, Vector3(PI / 2, 0, 0),
		Vector3.ONE, 14)
	var tag := MeshBuilder.new()
	_heart(tag, 0.028, 0.008, GOLD)
	mesh.stamp(tag, Transform3D(Basis(Vector3.UP, PI / 2), throat + Vector3(0.007, -0.021, 0)))
	if bow:
		var ribbon := MeshBuilder.new()
		_bow(ribbon, colour)
		mesh.stamp(ribbon, Transform3D(Basis(Vector3.BACK, 0.16) * Basis.from_scale(Vector3.ONE * 1.35),
			_on_vest(0.94, PI, 0.006)))


## Two full loops, a knot and two tails, standing side-on to the run, where it
## reads as a bow instead of a line.
static func _bow(mesh: MeshBuilder, colour: Color) -> void:
	for side: float in [1.0, -1.0]:
		var lean := Vector3(0, 0, 0.42 * side)
		mesh.ellipsoid(Vector3(0.0215 * side, 0.0165, 0), Vector3(0.040, 0.031, 0.022), colour, 18, lean)
		for face: float in [1.0, -1.0]:
			mesh.ellipsoid(Vector3(0.0235 * side, 0.0170, 0.0075 * face), Vector3(0.020, 0.0145, 0.010),
				colour.darkened(0.28), 14, lean)
			mesh.ellipsoid(Vector3(0.0125 * side, -0.0010, 0.012 * face), Vector3(0.012, 0.030, 0.008),
				colour.darkened(0.08), 12, Vector3(0.45 * face, 0, 0.55 * side))
	mesh.ellipsoid(Vector3(0, 0.0125, 0), Vector3(0.0165, 0.0185, 0.0230), Art.BLOSSOM, 14)


## A puffed heart facing z, `size` across.
static func _heart(mesh: MeshBuilder, size: float, depth: float, colour: Color) -> void:
	const POINTS := 22
	var outline := PackedVector2Array()
	for step in POINTS:
		var angle := TAU * step / POINTS
		outline.append(Vector2(16.0 * pow(sin(angle), 3.0),
			13.0 * cos(angle) - 5.0 * cos(2.0 * angle) - 2.0 * cos(3.0 * angle) - cos(4.0 * angle) + 2.0)
			* size / 32.0)
	var rows: Array[PackedVector3Array] = []
	var paint: Array[PackedColorArray] = []
	var tone := PackedColorArray()
	tone.resize(POINTS)
	tone.fill(colour)
	for ring: Vector2 in [Vector2(0.0, 0.5), Vector2(0.62, 0.46), Vector2(0.9, 0.28), Vector2(1.0, 0.0),
			Vector2(0.9, -0.28), Vector2(0.62, -0.46), Vector2(0.0, -0.5)]:
		var row := PackedVector3Array()
		for point in outline:
			row.append(Vector3(point.x * ring.x, point.y * ring.x, ring.y * depth))
		rows.append(row)
		paint.append(tone)
	mesh.skin(rows, paint)


## A point on the vest, `along` from her neck ring (0) to the strap behind her
## front legs (1). An `angle` of 0 is her throat and tummy, a quarter turn her
## near side and a half turn her back.
static func _on_vest(along: float, angle: float, lift: float) -> Vector3:
	return _on_ring(NECK.lerp(GIRTH, along), lerpf(NECK_TILT, GIRTH_TILT, along), angle, lift)


## A point on the slanted ring round her neck, `across` metres up it.
static func _on_neck(angle: float, lift: float, across := 0.0) -> Vector3:
	var center := NECK + Basis(Vector3.BACK, NECK_TILT) * Vector3(0, across, 0)
	return _on_ring(center, NECK_TILT, angle, lift)


## Everything here hangs from the collar socket, so that is what it is measured
## from, although her clay is not.
static func _on_ring(core: Vector3, tilt: float, angle: float, lift: float) -> Vector3:
	var out := Basis(Vector3.BACK, tilt) * Vector3(cos(angle), 0.0, sin(angle))
	return DolceParts.on_torso(core, out) + out * lift - NECK


## A flat strap, not a hoop: `half_width` along the neck, `thickness` off it.
static func _band(mesh: MeshBuilder, colour: Color, half_width: float, thickness: float) -> void:
	const AROUND := 36
	var shade := colour.darkened(0.2)
	var rows: Array[PackedVector3Array] = []
	var paint: Array[PackedColorArray] = []
	for edge: Array in [[-1.0, -0.002, shade], [-1.0, 0.75, shade], [-0.65, 1.0, colour],
			[0.65, 1.0, colour], [1.0, 0.75, shade], [1.0, -0.002, shade]]:
		var ring := PackedVector3Array()
		var tone := PackedColorArray()
		for segment in AROUND:
			ring.append(_on_neck(TAU * segment / AROUND, float(edge[1]) * thickness,
				float(edge[0]) * half_width))
			tone.append(edge[2])
		rows.append(ring)
		paint.append(tone)
	mesh.skin(rows, paint)


# --------------------------------------------------------------------------
# Hats
# --------------------------------------------------------------------------


## A hat for the head pivot, or null for no hat.
static func hat_mesh(id: String) -> ArrayMesh:
	if id.is_empty() or item(id).is_empty():
		return null
	var key := "hat_" + id
	if not _cache.has(key):
		var hat := MeshBuilder.new()
		var colour := color_of(id)
		match id:
			Options.HAT_PARTY:
				_party_hat(hat, colour)
			Options.HAT_FLOWERS:
				_flower_crown(hat, colour)
			Options.HAT_CHEF:
				_chef_hat(hat, colour)
			Options.HAT_SOMBRERO:
				_sombrero(hat, colour)
			_:
				hat.cylinder(Vector3(0, 0.03, 0), 0.05, 0.07, colour, Vector3.ZERO, 18)
		var mesh := MeshBuilder.new()
		mesh.stamp(hat, Transform3D(Basis.from_euler(HAT_TILT) * Basis.from_scale(Vector3.ONE * HAT_FIT),
			HAT_AT))
		_cache[key] = mesh.finish()
	return _cache[key]


static func _hat_point(up: float, angle := 0.0, radius := 0.0) -> Vector3:
	return Vector3(cos(angle) * radius, up, sin(angle) * radius)


static func _party_hat(mesh: MeshBuilder, colour: Color) -> void:
	mesh.cylinder(_hat_point(0.050), 0.042, 0.115, colour, Vector3.ZERO, 24, 0.04)
	# Confetti spots wind up the cone.
	for spot in 11:
		var up := 0.010 + spot * 0.0078
		var radius := 0.042 * (1.0 - (up + 0.0075) / 0.120)
		mesh.ellipsoid(_hat_point(up, spot * 2.4, radius), Vector3.ONE * 0.012,
			[Art.CREAM, Art.MUSTARD, Color("6fc3e8")][spot % 3], 8)
	mesh.torus(_hat_point(-0.004), 0.036, 0.049, Color("6fc3e8"))
	for tuft in 9:
		var angle := TAU * tuft / 9.0
		mesh.ellipsoid(_hat_point(0.110 + 0.006 * (tuft % 2), angle, 0.010), Vector3.ONE * 0.017,
			Art.MUSTARD if tuft % 2 == 0 else Art.CREAM, 8)


static func _flower_crown(mesh: MeshBuilder, colour: Color) -> void:
	var petals: Array[Color] = [colour, Color("ef8f8a"), Color("f7f2e8"), Color("a78bd0")]
	mesh.torus(_hat_point(-0.012), 0.050, 0.060, Art.LETTUCE.darkened(0.15))
	for bloom in 8:
		var angle := TAU * (bloom + 0.25) / 8.0
		var at := _hat_point(-0.008, angle, 0.058)
		var facing := Basis(Quaternion(Vector3.UP,
			Vector3(cos(angle) * 0.8, 0.6, sin(angle) * 0.8).normalized()))
		for petal in 5:
			var turn := TAU * petal / 5.0
			mesh.ellipsoid(at + facing * Vector3(cos(turn) * 0.0125, 0.003, sin(turn) * 0.0125),
				Vector3(0.0165, 0.007, 0.0165), petals[bloom % 4], 8, facing.get_euler())
		mesh.ellipsoid(at + facing * Vector3(0, 0.007, 0), Vector3.ONE * 0.011,
			Color("f6d04e") if bloom % 4 != 0 else Color("8a5a3c"), 8)
		mesh.ellipsoid(_hat_point(-0.014, angle + 0.39, 0.059), Vector3(0.020, 0.007, 0.012),
			Art.LETTUCE, 8, Vector3(0, -angle, 0.5))


static func _chef_hat(mesh: MeshBuilder, colour: Color) -> void:
	var shade := colour.darkened(0.12)
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, -0.012), Vector2(0.046, -0.012), Vector2(0.047, 0.024), Vector2(0.047, 0.024),
		Vector2(0.050, 0.028), Vector2(0.0, 0.030),
	]), PackedColorArray([shade, shade, colour, colour, shade, shade]), 24)
	# Gathered puffs round a taller crown: a toque, not a mushroom.
	for puff in 7:
		var angle := TAU * puff / 7.0
		mesh.ellipsoid(_hat_point(0.050, angle, 0.034), Vector3(0.050, 0.058, 0.050),
			colour if puff % 2 == 0 else colour.darkened(0.04), 14)
	mesh.ellipsoid(_hat_point(0.062), Vector3(0.082, 0.056, 0.082), colour, 18)


static func _sombrero(mesh: MeshBuilder, colour: Color) -> void:
	var trim := Art.KETCHUP
	var straw := colour.lightened(0.12)
	mesh.lathe(Vector3(0, 0.006, 0), PackedVector2Array([
		Vector2(0.0, -0.014), Vector2(0.060, -0.012), Vector2(0.100, -0.007), Vector2(0.123, 0.012),
		Vector2(0.129, 0.022), Vector2(0.125, 0.024), Vector2(0.118, 0.016), Vector2(0.095, 0.0),
		Vector2(0.060, -0.004), Vector2(0.047, 0.0), Vector2(0.044, 0.022), Vector2(0.039, 0.046),
		Vector2(0.028, 0.062), Vector2(0.012, 0.068), Vector2(0.0, 0.067),
	]), PackedColorArray([
		colour.darkened(0.25), colour.darkened(0.25), colour.darkened(0.2), trim, trim, trim,
		straw, colour, colour, trim, trim, straw, straw, colour, colour,
	]), 32)
	for stitch in 16:
		var angle := TAU * stitch / 16.0
		mesh.ellipsoid(_hat_point(0.014, angle, 0.107), Vector3(0.012, 0.006, 0.012),
			Art.CREAM if stitch % 2 == 0 else Color("4fa3a0"), 6)


# --------------------------------------------------------------------------
# Neck
# --------------------------------------------------------------------------


## A bandana or cape for the collar socket, or null for neither.
static func neck_mesh(id: String) -> ArrayMesh:
	if id.is_empty() or item(id).is_empty():
		return null
	var key := "neck_" + id
	if not _cache.has(key):
		var mesh := MeshBuilder.new()
		if id == Options.CAPE_HERO:
			_cape(mesh, color_of(id))
		else:
			_bandana(mesh, color_of(id))
		_cache[key] = mesh.finish()
	return _cache[key]


## Rolled round the neck, knotted at the nape, its point down over her bib.
static func _bandana(mesh: MeshBuilder, colour: Color) -> void:
	_band(mesh, colour, 0.0170, 0.0135)
	var fold := colour.darkened(0.14)
	const ACROSS := 14
	const DOWN := 9
	var front: Array[PackedVector3Array] = []
	var paint: Array[PackedColorArray] = []
	for step in DOWN + 1:
		var down := float(step) / DOWN
		var spread := 1.15 * (1.0 - down * 0.96)
		var row := PackedVector3Array()
		var tones := PackedColorArray()
		for column in ACROSS + 1:
			# Lies on her chest from the throat down to between her front legs.
			var angle := lerpf(-spread, spread, float(column) / ACROSS)
			row.append(_on_kerchief(angle, down))
			tones.append(colour)
		front.append(row)
		paint.append(tones)
	_cloth(mesh, front, paint, fold, 0.004)
	for spot: Vector2 in [
		Vector2(-0.62, 0.16), Vector2(0.0, 0.14), Vector2(0.62, 0.16), Vector2(-0.32, 0.36),
		Vector2(0.32, 0.36), Vector2(0.0, 0.56), Vector2(-0.92, 0.10), Vector2(0.92, 0.10),
	]:
		var skin := _on_vest(spot.y * 0.62, spot.x, 0.0)
		var out := (_on_vest(spot.y * 0.62, spot.x, 0.02) - skin).normalized()
		mesh.ellipsoid(_on_kerchief(spot.x, spot.y), Vector3(0.0125, 0.0030, 0.0125), Art.CREAM, 10,
			Basis(Quaternion(Vector3.UP, out)).get_euler())
	var nape := _on_neck(PI, 0.018)
	mesh.ellipsoid(nape, Vector3(0.026, 0.023, 0.030), colour, 12)
	for side: float in [-1.0, 1.0]:
		mesh.ellipsoid(nape + Vector3(-0.016, 0.004, 0.017 * side), Vector3(0.040, 0.012, 0.021),
			fold, 10, Vector3(0, 0.55 * side, -0.35))


## A point on the front of the bandana, `down` from her throat (0) to its tip (1).
static func _on_kerchief(angle: float, down: float) -> Vector3:
	return _on_vest(down * 0.62, angle * (1.0 - 0.25 * down), 0.0135 - 0.002 * down)


## Clasped at the throat and draped over her back as far as her tail, with a
## hem that kicks up behind her.
static func _cape(mesh: MeshBuilder, colour: Color) -> void:
	_band(mesh, Art.MUSTARD, 0.0085, 0.0110)
	const ALONG := 12
	const ACROSS := 16
	const HEM := 0.90
	var over: Array[PackedVector3Array] = []
	var paint: Array[PackedColorArray] = []
	# The hem has a row of its own on each side of the line, so its edge is sharp.
	for step in ALONG + 3:
		var hemmed := step > ALONG
		var back := lerpf(HEM, 1.0, step - ALONG - 1) if hemmed else HEM * step / ALONG
		var core := Vector3(lerpf(0.040, -0.120, back), 0.004, 0.0)
		var flare := 0.012 + 0.030 * back * back
		var half := lerpf(1.15, 1.55, smoothstep(0.0, 0.7, back))
		var row := PackedVector3Array()
		var tones := PackedColorArray()
		for column in ACROSS + 1:
			var turn := lerpf(-half, half, float(column) / ACROSS)
			var ripple := 0.0050 * back * sin(turn * 7.0)
			var out := Vector3(0, cos(turn), sin(turn))
			row.append(DolceParts.on_torso(core, out) + out * (flare + ripple)
				- NECK - Vector3(0.030 * back * back, 0, 0))
			tones.append(Art.MUSTARD if hemmed else colour.lightened(0.05 * cos(turn * 7.0)))
		over.append(row)
		paint.append(tones)
	_cloth(mesh, over, paint, Art.KETCHUP.darkened(0.1), 0.006)


## Gives a drape its underside: `rows` across the cloth, lined in `lining` and
## `thickness` through toward her middle.
static func _cloth(
	mesh: MeshBuilder, rows: Array[PackedVector3Array], paint: Array[PackedColorArray],
	lining: Color, thickness: float
) -> void:
	var rings: Array[PackedVector3Array] = []
	var tones: Array[PackedColorArray] = []
	for index in rows.size():
		var ring := rows[index].duplicate()
		var tone := paint[index].duplicate()
		for column in range(rows[index].size() - 1, -1, -1):
			var point := rows[index][column]
			var inward := -(point + NECK - Vector3(point.x + NECK.x, 0, 0)).normalized()
			ring.append(point + inward * thickness)
			tone.append(lining)
		rings.append(ring)
		tones.append(tone)
	mesh.skin(rings, tones)
