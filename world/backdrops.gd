extends RefCounted

## The scenery behind the run, in recycled tiles: a far skyline, a middle
## distance in front of it and toy clouds above (DESIGN §7.1).
##
## The camera is orthographic, so nothing shrinks or slows with distance on its
## own: each layer's scale, parallax and haze are what make it read as far
## away. All of it is geometry, one surface per layer and tile, and quieter in
## colour than the course so that nothing back here looks like a pickup.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const ChunkLibrary = preload("res://games/dolces_adventure/chunk_library.gd")
const BiomeProps = preload("res://games/dolces_adventure/world/biome_props.gd")
const Greenery = preload("res://games/dolces_adventure/world/greenery.gd")

const FAR := "far"
const MIDDLE := "middle"
const CLOUDS := "clouds"
## One tile's width in metres, before a layer's scale.
const TILE := 40.0
## How deep each layer sits, how fast it scrolls relative to the playfield and
## how much it is shrunk; `lift` raises it off the ground line, in metres.
const LAYERS := {
	CLOUDS: {"depth": -40.0, "parallax": 0.10, "scale": 0.50, "lift": 2.3},
	FAR: {"depth": -16.0, "parallax": 0.28, "scale": 0.42, "lift": 0.0},
	MIDDLE: {"depth": -10.5, "parallax": 0.55, "scale": 0.62, "lift": -0.05},
}

const HAZE := Color("cfdfe4")
## Which of the Backyard's houses is the corner bakery: one in the opening view.
const BAKERY := 4


## One tile of `layer`, `TILE` metres wide, its ground line at y = 0:
## `{lit, glow, halo}`.
static func tile(layer: String, biome: int) -> Dictionary:
	var lit := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var halo := MeshBuilder.new()
	if layer == CLOUDS:
		_clouds(lit)
	elif layer == FAR:
		match biome:
			ChunkLibrary.Biome.PARK:
				_park_far(lit)
			ChunkLibrary.Biome.STREET:
				_street_far(lit)
			ChunkLibrary.Biome.PIER:
				_pier_far(lit, glow)
			ChunkLibrary.Biome.MARKET:
				_market_far(lit, glow)
			_:
				_backyard_far(lit)
	else:
		match biome:
			ChunkLibrary.Biome.PARK:
				_park_middle(lit)
			ChunkLibrary.Biome.STREET:
				_street_middle(lit)
			ChunkLibrary.Biome.PIER:
				_pier_middle(lit)
			ChunkLibrary.Biome.MARKET:
				_market_middle(lit, glow, halo)
			_:
				_backyard_middle(lit)
	for mesh: MeshBuilder in [lit, glow]:
		mesh.trim(Art.VIEWS)
	return {"lit": lit.finish(), "glow": glow.finish(), "halo": halo.finish()}


static func _at(x: float, z := 0.0, size := 1.0, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(x, 0, z))


static func _clouds(mesh: MeshBuilder) -> void:
	for cloud: Array in [[3.0, 4.6, 1.0], [12.5, 8.2, 0.75], [20.0, 5.6, 1.25], [29.5, 9.6, 0.9],
			[36.0, 6.6, 0.7], [8.0, 13.0, 1.1], [25.0, 15.5, 1.0], [34.0, 19.0, 1.2], [15.0, 21.0, 0.9]]:
		var at := Vector3(cloud[0], cloud[1], 0)
		var size: float = cloud[2]
		var puff := MeshBuilder.new()
		puff.sculpt(Vector3(0, 0.15, 0), [
			[Vector3(0, 0.0, 0), Vector3(2.1, 0.55, 0.8)],
			[Vector3(-0.75, 0.40, 0), Vector3(0.85, 0.70, 0.7)],
			[Vector3(0.45, 0.62, 0), Vector3(1.05, 0.90, 0.8)],
			[Vector3(1.45, 0.20, 0), Vector3(0.70, 0.50, 0.6)],
		], 0.25, func(point: Vector3) -> Color:
			return Color("ecd5e3").lerp(Color("fffdf8"), smoothstep(-0.35, 0.55, point.y)), 26, 18)
		mesh.stamp(puff, Transform3D(Basis.from_scale(Vector3.ONE * size), at))


## Soft land forms: a wide mound whose colour pales as it recedes.
static func _hill(mesh: MeshBuilder, at: Vector3, size: Vector3, tint: Color) -> void:
	var from := mesh.mark()
	mesh.ellipsoid(at, size, tint, 28)
	mesh.repaint(from, func(point: Vector3, _color: Color) -> Color:
		return tint.darkened(0.07).lerp(tint.lightened(0.13),
			smoothstep(at.y, at.y + size.y * 0.5, point.y)))


# --------------------------------------------------------------------------
# The Backyard: the rest of the street's gardens
# --------------------------------------------------------------------------


static func _backyard_far(mesh: MeshBuilder) -> void:
	for hill: Array in [[4.0, 9.0, Color("b7dcaa")], [17.0, 11.0, Color("a9d39f")],
			[31.0, 9.6, Color("b7dcaa")], [40.0, 7.0, Color("a9d39f")]]:
		_hill(mesh, Vector3(hill[0], -0.5, -7.0), Vector3(19.0, hill[1], 3.0), hill[2])
	var walls: Array[Color] = [Color("fbecd8"), Color("d8e8f0"), Color("fbdcd0"), Color("e8efd8"),
		Color("fbe7d2")]
	var roofs: Array[Color] = [Color("dc8276"), Color("93a3cc"), Color("e0a07c"), Color("a990c2"),
		Color("d8788a")]
	for index in 5:
		var at := Vector3(index * 8.0 + 3.0, 0, 0)
		_house(mesh, at, walls[index], roofs[index], index)
		if index == BAKERY:
			_corner_bakery(mesh, at)
		# Every other garden has a cherry in flower.
		var leaf := Art.PETAL if index % 2 == 1 else Color("78b468")
		mesh.stamp(Greenery.tree(index, leaf),
			_at(index * 8.0 + 6.7, -0.6, 1.5 + 0.2 * (index % 2)))
		mesh.stamp(Greenery.bush(index, Color("73ad5e")), _at(index * 8.0 + 5.6, 1.2, 1.9))
		mesh.stamp(Greenery.bush(index + 1, Color("73ad5e")), _at(index * 8.0 + 0.3, 1.2, 1.7))


## The street's landmark: a striped, scalloped awning over the front windows and
## a loaf on a post above the roof, so it reads as a bakery with no lettering.
static func _corner_bakery(mesh: MeshBuilder, at: Vector3) -> void:
	var berry := Color("cf6a78")
	var cream := Color("fbf6ea")
	for stripe in 9:
		var color := berry if stripe % 2 == 0 else cream
		var hem := at + Vector3((stripe - 4) * 0.52, 2.12, 1.72)
		mesh.box(hem, Vector3(0.52, 0.12, 1.10), color, Vector3(0.30, 0, 0))
		mesh.cylinder(hem + Vector3(0, -0.19, 0.52), 0.26, 0.08, color, Vector3(PI / 2, 0, 0), 14)
	var loaf := at + Vector3(0, 5.35, 0.75)
	mesh.box(loaf - Vector3(0, 0.85, 0), Vector3(0.18, 1.5, 0.18), Color("7a5638"))
	mesh.ellipsoid(loaf, Vector3(2.60, 1.10, 0.62), Color("c08a4c"), 24)
	mesh.ellipsoid(loaf + Vector3(0, 0.10, 0.08), Vector3(2.35, 0.88, 0.58), Color("d8a463"), 24)
	for cut in 3:
		mesh.ellipsoid(loaf + Vector3((cut - 1) * 0.58, 0.16, 0.34), Vector3(0.15, 0.56, 0.12),
			Color("f3dcb0"), 12, Vector3(0, 0, -0.45))


static func _house(mesh: MeshBuilder, at: Vector3, wall: Color, roof: Color, variant: int) -> void:
	var tall := 2.7 + 0.8 * (variant % 2)
	var half := 2.1
	mesh.box(at + Vector3(0, tall * 0.5, 0), Vector3(half * 2.0, tall, 2.4), wall)
	var rise := 1.55
	if variant % 3 == 1:
		# Side-on: a hipped roof instead of a gable.
		mesh.extrude(PackedVector2Array([
			Vector2(at.x - half - 0.35, tall), Vector2(at.x + half + 0.35, tall),
			Vector2(at.x + half - 0.75, tall + rise), Vector2(at.x - half + 0.75, tall + rise),
		]), 2.8, roof)
	else:
		mesh.extrude(PackedVector2Array([
			Vector2(at.x - half, tall), Vector2(at.x + half, tall), Vector2(at.x, tall + rise + 0.2),
		]), 2.4, wall.lightened(0.04))
		for side: float in [-1.0, 1.0]:
			var slope := atan2(rise + 0.2, half)
			mesh.box(at + Vector3(side * half * 0.53, tall + (rise + 0.2) * 0.5, 0.05),
				Vector3(half / cos(slope) + 0.42, 0.20, 2.9), roof, Vector3(0, 0, -side * slope))
		mesh.cylinder(at + Vector3(0, tall + 0.62, 1.21), 0.30, 0.06, Color("fbf6ea"), Vector3(PI / 2, 0, 0), 16)
		mesh.cylinder(at + Vector3(0, tall + 0.62, 1.24), 0.21, 0.06, Color("8fb4c8"), Vector3(PI / 2, 0, 0), 16)
	mesh.box(at + Vector3(1.15, tall + rise * 0.75, -0.3), Vector3(0.45, 1.5, 0.45), Color("b5725c"))
	mesh.box(at + Vector3(1.15, tall + rise * 0.75 + 0.78, -0.3), Vector3(0.58, 0.14, 0.58), Color("8a5a4c"))
	mesh.box(at + Vector3(-0.1, 0.80, 1.22), Vector3(0.92, 1.60, 0.06), Color("fbf6ea"))
	mesh.box(at + Vector3(-0.1, 0.76, 1.25), Vector3(0.72, 1.46, 0.06), roof.darkened(0.12))
	mesh.box(at + Vector3(-0.1, 0.07, 1.45), Vector3(1.2, 0.14, 0.5), Color("cfc6b6"))
	for window: float in [-1.35, 1.2]:
		_window(mesh, at + Vector3(window, 1.45, 1.22), Vector2(0.80, 0.90), Color("8fb4c8"))
		mesh.box(at + Vector3(window, 0.90, 1.32), Vector3(0.92, 0.16, 0.20), Color("9a6a4c"))
		mesh.ellipsoid(at + Vector3(window, 1.02, 1.36), Vector3(0.84, 0.22, 0.22), Color("e58a8a"), 8)


static func _window(mesh: MeshBuilder, at: Vector3, size: Vector2, pane: Color) -> void:
	mesh.box(at, Vector3(size.x + 0.16, size.y + 0.16, 0.05), Color("fbf6ea"))
	mesh.box(at + Vector3(0, 0, 0.02), Vector3(size.x, size.y, 0.05), pane)
	mesh.box(at + Vector3(-size.x * 0.18, size.y * 0.16, 0.035), Vector3(size.x * 0.3, size.y * 0.42, 0.04),
		pane.lightened(0.28))
	mesh.box(at + Vector3(0, 0, 0.04), Vector3(0.06, size.y, 0.05), Color("fbf6ea"))
	mesh.box(at + Vector3(0, 0, 0.04), Vector3(size.x, 0.06, 0.05), Color("fbf6ea"))


static func _backyard_middle(mesh: MeshBuilder) -> void:
	mesh.stamp(Greenery.tree(0), _at(3.0, 0.0, 1.35))
	mesh.stamp(Greenery.tree(4), _at(17.5, -0.8, 1.55, 1.0))
	mesh.stamp(Greenery.tree(2, Art.PETAL), _at(33.0, 0.2, 1.30))
	for bush: Array in [[5.4, 1.0], [14.6, 1.2], [20.0, 0.9], [30.6, 1.1], [37.5, 1.3]]:
		mesh.stamp(Greenery.bush(int(bush[0]), Greenery.LEAF, Color("fdf8ec") if bush[1] > 1.05 \
			else Color.TRANSPARENT), _at(bush[0], 0.4, bush[1]))
	# Washing day: socks, a shirt and a towel between two posts.
	for post: float in [8.0, 12.6]:
		mesh.cylinder(Vector3(post, 1.0, 0.3), 0.055, 2.0, Color("e9e1d0"), Vector3.ZERO, 8)
		mesh.box(Vector3(post, 1.92, 0.3), Vector3(0.07, 0.07, 0.9), Color("e9e1d0"))
	mesh.beam(Vector3(8.0, 1.90, 0.3), Vector3(12.6, 1.90, 0.3), 0.025, Color("f7f3ea"))
	for cloth: Array in [[8.8, 0.62, 0.72, Color("f0978a")], [9.7, 0.80, 0.55, Color("93c4e8")],
			[10.75, 0.95, 0.95, Color("fbf6ea")], [11.8, 0.55, 0.70, Color("f8d27c")]]:
		mesh.box(Vector3(cloth[0], 1.90 - cloth[2] * 0.5, 0.3), Vector3(cloth[1], cloth[2], 0.03), cloth[3])
	# A shed, and a swing for somebody taller than Dolce.
	mesh.box(Vector3(24.0, 0.85, 0), Vector3(2.0, 1.7, 1.3), Color("a5cbbb"))
	for plank in 6:
		mesh.box(Vector3(23.2 + plank * 0.32, 0.85, 0.655), Vector3(0.02, 1.66, 0.02), Color("88b0a2"))
	mesh.box(Vector3(24.0, 0.70, 0.67), Vector3(0.75, 1.36, 0.04), Color("f0e6d2"))
	mesh.extrude(PackedVector2Array([Vector2(22.85, 1.68), Vector2(25.15, 1.68), Vector2(24.0, 2.35)]),
		1.6, Color("d98272"))
	for leg: float in [27.0, 29.2]:
		mesh.beam(Vector3(leg - 0.28, 0, 0.5), Vector3(leg, 2.05, 0.1), 0.07, Color("d96f52"))
		mesh.beam(Vector3(leg + 0.28, 0, -0.3), Vector3(leg, 2.05, 0.1), 0.07, Color("d96f52"))
	mesh.beam(Vector3(26.9, 2.05, 0.1), Vector3(29.3, 2.05, 0.1), 0.08, Color("d96f52"))
	for rope: float in [27.85, 28.35]:
		mesh.beam(Vector3(rope, 0.55, 0.1), Vector3(rope, 2.05, 0.1), 0.025, Color("f7f3ea"))
	mesh.box(Vector3(28.1, 0.55, 0.1), Vector3(0.66, 0.06, 0.28), Color("a8744a"))


# --------------------------------------------------------------------------
# The Park
# --------------------------------------------------------------------------


static func _park_far(mesh: MeshBuilder) -> void:
	for hill: Array in [[2.0, 12.0, 20.0, Color("c1e2bd")], [20.0, 14.5, 24.0, Color("b5dab3")],
			[38.0, 11.0, 18.0, Color("c1e2bd")]]:
		_hill(mesh, Vector3(hill[0], -1.0, -8.0), Vector3(hill[2], hill[1], 3.0), hill[3])
	for hill: Array in [[-1.0, 6.4], [10.5, 8.2], [24.0, 6.8], [35.0, 8.0]]:
		_hill(mesh, Vector3(hill[0], -0.6, -3.0), Vector3(17.0, hill[1], 3.0), Color("9dd092"))
	# Trees stand on the ground line in front of the hills, trunks and all.
	for tree in 9:
		var x := 1.4 + tree * 4.4
		if tree % 3 == 2:
			mesh.stamp(Greenery.fir(Color("6ba07c")), _at(x, 0.4, 1.7 + 0.2 * (tree % 2)))
			mesh.stamp(Greenery.fir(Color("78ac86")), _at(x + 1.5, -0.2, 1.35))
		else:
			mesh.stamp(Greenery.tree(tree, Color("7db877") if tree % 2 == 0 else Art.PETAL),
				_at(x, 0.2, 1.45 + 0.25 * (tree % 2), tree))
	# A bandstand, for a landmark.
	var at := Vector3(27.6, 0, 1.6)
	mesh.cylinder(at + Vector3(0, 0.25, 0), 1.75, 0.5, Color("e6dcc8"), Vector3.ZERO, 8)
	for pillar in 8:
		var angle := TAU * (pillar + 0.5) / 8.0
		mesh.cylinder(at + Vector3(cos(angle) * 1.5, 1.40, sin(angle) * 1.5), 0.07, 1.9,
			Color("fbf6ea"), Vector3.ZERO, 6)
	mesh.cylinder(at + Vector3(0, 2.85, 0), 2.05, 1.0, Color("dd8494"), Vector3.ZERO, 8, 0.12)
	mesh.ellipsoid(at + Vector3(0, 3.48, 0), Vector3.ONE * 0.34, Color("f0c05a"), 10)


static func _park_middle(mesh: MeshBuilder) -> void:
	for tree: Array in [[2.5, 0, 1.45], [9.0, 5, 1.20], [19.5, 1, 1.60], [30.0, 3, 1.30], [36.0, 2, 1.5]]:
		mesh.stamp(Greenery.tree(tree[1], Art.PETAL if tree[1] == 5 else Greenery.LEAF),
			_at(tree[0], 0.0, tree[2], tree[0]))
	for bush: Array in [[4.6, 1.2], [11.4, 0.9], [17.2, 1.1], [27.4, 1.2], [33.4, 1.0]]:
		mesh.stamp(Greenery.bush(int(bush[0]), Greenery.LEAF_DARK), _at(bush[0], 0.5, bush[1]))
	# A little arched bridge over nothing in particular.
	var stone := Color("cbbfa8")
	var arch := PackedVector2Array([Vector2(12.6, 0.0), Vector2(13.4, 0.0)])
	for step in 9:
		var angle := PI - PI * step / 8.0
		arch.append(Vector2(14.6 + cos(angle) * 1.0, sin(angle) * 0.72))
	arch.append(Vector2(16.6, 0.0))
	for step in 11:
		var along := 1.0 - step / 5.0
		arch.append(Vector2(14.6 + along * 2.0, 0.42 + 0.78 * (1.0 - along * along)))
	mesh.extrude(arch, 0.9, stone)
	for post in 7:
		var along := -1.0 + post / 3.0
		mesh.box(Vector3(14.6 + along * 1.85, 0.66 + 0.78 * (1.0 - along * along), 0.40),
			Vector3(0.10, 0.48, 0.10), Color("fbf6ea"))
	# A kite that somebody has let go of.
	mesh.extrude(PackedVector2Array([Vector2(23.6, 5.0), Vector2(24.2, 5.8), Vector2(23.6, 6.4),
		Vector2(23.0, 5.8)]), 0.05, Color("a68bdc"))
	for bow in 4:
		mesh.ellipsoid(Vector3(23.5 - 0.22 * sin(bow * 1.4), 4.72 - bow * 0.36, 0), Vector3(0.24, 0.11, 0.04),
			Color("f8d27c") if bow % 2 == 0 else Art.PETAL, 8)


# --------------------------------------------------------------------------
# Main Street
# --------------------------------------------------------------------------


static func _street_far(mesh: MeshBuilder) -> void:
	var tones: Array[Color] = [Color("e4cfc2"), Color("c0cbe0"), Color("efd6cc"), Color("d6b8b8"),
		Color("d2dada")]
	for block in 9:
		var x := block * TILE / 9.0 + 2.2
		var tall := 6.6 + float((block * 37) % 5) * 1.5
		var tone := tones[block % 5].lerp(HAZE, 0.30)
		mesh.box(Vector3(x, tall * 0.5, -1.0), Vector3(4.1, tall, 3.0), tone)
		mesh.box(Vector3(x, tall + 0.10, -1.0), Vector3(4.35, 0.28, 3.2), tone.lightened(0.22))
		if block % 3 == 0:
			# Water towers: nothing else says "city roof" so quickly.
			for leg: float in [-0.5, 0.5]:
				mesh.beam(Vector3(x + leg, tall, -0.6), Vector3(x + leg * 0.8, tall + 0.9, -0.6), 0.10,
					Color("8a7f7a"))
			mesh.cylinder(Vector3(x, tall + 1.5, -0.6), 0.66, 1.2, Color("b08a70"), Vector3.ZERO, 14)
			mesh.cylinder(Vector3(x, tall + 2.35, -0.6), 0.78, 0.55, Color("8f7a78"), Vector3.ZERO, 14, 0.05)
		elif block % 3 == 1:
			mesh.box(Vector3(x - 0.6, tall + 0.45, -0.8), Vector3(1.3, 0.7, 1.2), tone.darkened(0.12))
		# Windows in quiet bands; it is the skyline that should read, not them.
		for floor_index in int((tall - 1.0) / 1.5):
			for window in 3:
				mesh.box(Vector3(x - 1.25 + window * 1.25, 1.5 + floor_index * 1.5, 0.51),
					Vector3(0.62, 0.82, 0.03), Color("8fa9ba").lerp(tone, 0.35))


static func _street_middle(mesh: MeshBuilder) -> void:
	var fronts: Array[Color] = [Color("f2b394"), Color("9ed0c4"), Color("f8dc9e"), Color("eba6a6"),
		Color("b8c4ec"), Color("f2dcc0"), Color("c6dfae")]
	var cloths: Array[Color] = [Color("de6a72"), Color("eca25c"), Color("4fa3b0"), Color("9575b8")]
	var names: Array[String] = ["BAKERY", "CAFE", "TACOS", "BOOKS", "RECORDS", "PET SHOP", "BURGERS"]
	const SHOPS := 7
	const WIDTH := TILE / SHOPS
	for shop in SHOPS:
		var x := (shop + 0.5) * WIDTH
		var tall := 4.5 + 0.55 * ((shop * 3) % 4)
		# A shade quieter than the props in front, so tacos still stand out.
		var front := fronts[shop].lerp(HAZE, 0.16).darkened(0.05)
		var trim := front.lightened(0.35)
		mesh.box(Vector3(x, tall * 0.5, -0.6), Vector3(WIDTH - 0.06, tall, 1.6), front)
		mesh.box(Vector3(x, tall + 0.08, -0.5), Vector3(WIDTH + 0.02, 0.30, 1.9), trim)
		mesh.box(Vector3(x, tall - 0.28, 0.24), Vector3(WIDTH - 0.3, 0.12, 0.10), trim)
		if shop % 3 == 1:
			mesh.extrude(PackedVector2Array([Vector2(x - 1.5, tall + 0.2), Vector2(x + 1.5, tall + 0.2),
				Vector2(x, tall + 1.0)]), 0.5, front.darkened(0.06))
		for window in 3:
			_window(mesh, Vector3(x - 1.65 + window * 1.65, 3.45, 0.21), Vector2(0.78, 1.05), Color("7f9fb4"))
		# The shopfront: plate glass, a door, an awning and a name.
		mesh.box(Vector3(x, 1.05, 0.22), Vector3(WIDTH - 0.5, 2.0, 0.04), trim)
		mesh.box(Vector3(x - 0.75, 1.10, 0.25), Vector3(3.0, 1.55, 0.04), Color("6f93a6"))
		mesh.box(Vector3(x - 1.55, 1.30, 0.28), Vector3(0.7, 1.0, 0.02), Color("a8c6d2"))
		mesh.box(Vector3(x + 1.75, 0.95, 0.25), Vector3(1.0, 1.85, 0.05), cloths[shop % 4].darkened(0.2))
		mesh.box(Vector3(x + 1.75, 1.20, 0.29), Vector3(0.66, 0.95, 0.02), Color("a8c6d2"))
		for stripe in 8:
			var color: Color = cloths[shop % 4] if stripe % 2 == 0 else Color("fbf3e2")
			var at := x - (WIDTH - 0.7) * 0.5 + (stripe + 0.5) * (WIDTH - 0.7) / 8.0
			mesh.box(Vector3(at, 2.05, 0.55), Vector3((WIDTH - 0.7) / 8.0, 0.07, 0.80), color, Vector3(0.40, 0, 0))
		mesh.box(Vector3(x, 2.52, 0.26), Vector3(WIDTH - 0.9, 0.46, 0.08), cloths[shop % 4].darkened(0.35))
		mesh.text(Vector3(x, 2.52, 0.31), names[shop], 0.34, Color("fbf3e2"), WIDTH - 1.4)
	for tree in 4:
		mesh.stamp(Greenery.tree(tree + 1, Art.PETAL if tree % 2 == 0 else Color("8cbf72")),
			_at(tree * 10.0 + 5.6, 1.7, 1.05))


# --------------------------------------------------------------------------
# The Boardwalk Pier
# --------------------------------------------------------------------------


static func _pier_far(mesh: MeshBuilder, glow: MeshBuilder) -> void:
	for island: Array in [[7.0, 4.6, 15.0], [15.5, 3.0, 9.0], [36.0, 4.0, 13.0]]:
		_hill(mesh, Vector3(island[0], -0.5, -7.0), Vector3(island[2], island[1], 3.0),
			Color("a4c6bb").lerp(Color("f2cdc8"), 0.35))
	# The big wheel at the end of the next pier along.
	var hub := Vector3(25.0, 4.5, -1.0)
	var steel := Color("f4ece0")
	for side: float in [-1.0, 1.0]:
		mesh.beam(hub, Vector3(hub.x + 1.9 * side, 0.4, -1.0), 0.20, steel.darkened(0.10))
	for ring: float in [3.5, 2.7]:
		mesh.torus(hub, ring - 0.07, ring + 0.07, Color("f0908c") if ring > 3.0 else steel,
			Vector3(PI / 2, 0, 0))
	for spoke in 12:
		var angle := TAU * spoke / 12.0
		var rim := hub + Vector3(cos(angle), sin(angle), 0) * 3.5
		mesh.beam(hub, rim, 0.07, steel)
		mesh.rounded_box(rim - Vector3(0, 0.40, -0.1), Vector3(0.62, 0.56, 0.5), 0.14,
			[Color("ee8088"), Color("72b4dc"), Color("f6c964")][spoke % 3])
		glow.ellipsoid(hub + Vector3(cos(angle + 0.26), sin(angle + 0.26), 0.05) * 3.5, Vector3.ONE * 0.20,
			BiomeProps.LANTERN, 8)
	mesh.cylinder(hub + Vector3(0, 0, 0.1), 0.42, 0.4, Color("f0b93f"), Vector3(PI / 2, 0, 0), 16)
	mesh.box(Vector3(26.0, 0.36, -1.0), Vector3(9.5, 0.24, 1.8), Color("b58f6a"))
	for pile in 7:
		mesh.box(Vector3(21.7 + pile * 1.45, 0.1, -0.4), Vector3(0.20, 0.5, 0.2), Color("8a6a50"))
	_marquee(mesh, Vector3(29.2, 0.48, -1.0), Color("ee8088"))
	# A lighthouse on the near island.
	var light := Vector3(6.0, 1.45, -5.0)
	mesh.lathe(light, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.62, 0.0), Vector2(0.56, 0.75), Vector2(0.56, 0.75), Vector2(0.50, 1.5),
		Vector2(0.50, 1.5), Vector2(0.44, 2.25), Vector2(0.44, 2.25), Vector2(0.40, 2.85),
		Vector2(0.56, 2.88), Vector2(0.56, 3.0), Vector2(0.0, 3.02),
	]), PackedColorArray([Color("fbf6ea"), Color("fbf6ea"), Color("fbf6ea"), Color("e2747a"),
		Color("e2747a"), Color("fbf6ea"), Color("fbf6ea"), Color("e2747a"), Color("e2747a"),
		Color("5b6572"), Color("5b6572"), Color("5b6572")]), 16)
	glow.cylinder(light + Vector3(0, 3.25, 0), 0.28, 0.50, BiomeProps.LANTERN, Vector3.ZERO, 12)
	mesh.cylinder(light + Vector3(0, 3.68, 0), 0.42, 0.40, Color("e2747a"), Vector3.ZERO, 14, 0.05)


static func _marquee(mesh: MeshBuilder, at: Vector3, cloth: Color) -> void:
	mesh.cylinder(at + Vector3(0, 0.55, 0), 1.0, 1.1, Color("fbf3e2"), Vector3.ZERO, 12)
	mesh.cylinder(at + Vector3(0, 1.60, 0), 1.25, 1.0, cloth, Vector3.ZERO, 12, 0.04)
	mesh.extrude(PackedVector2Array([Vector2(at.x, at.y + 2.1), Vector2(at.x + 0.6, at.y + 2.35),
		Vector2(at.x, at.y + 2.6)]), 0.04, Color("f0b93f"))


static func _pier_middle(mesh: MeshBuilder) -> void:
	# Long low swells, so the sea is never a flat card.
	for swell in 12:
		var x := fposmod(swell * 7.3, TILE)
		mesh.ellipsoid(Vector3(x, 0.0, 6.0 - swell * 0.9), Vector3(4.6, 0.10, 0.35),
			Color("8ed0dd") if swell % 2 == 0 else Color("cbebf0"), 12)
	_sailboat(mesh, Vector3(7.0, 0.0, 0.5), 1.0, Color("ee8088"))
	_sailboat(mesh, Vector3(27.5, 0.0, 2.0), 1.35, Color("f6c964"))
	_sailboat(mesh, Vector3(35.5, 0.0, -1.2), 0.75, Color("4f7fb0"))
	# Gulls who have not noticed the fries yet.
	for gull: Vector2 in [Vector2(13.0, 5.4), Vector2(14.6, 6.1), Vector2(30.6, 5.8)]:
		for side: float in [-1.0, 1.0]:
			mesh.beam(Vector3(gull.x, gull.y, 0), Vector3(gull.x + 0.42 * side, gull.y + 0.20, 0), 0.055,
				Color("fbf6ea"))


static func _sailboat(mesh: MeshBuilder, at: Vector3, size: float, sail: Color) -> void:
	var boat := MeshBuilder.new()
	boat.extrude(PackedVector2Array([Vector2(-0.95, 0.42), Vector2(-0.70, -0.04), Vector2(0.72, -0.04),
		Vector2(1.18, 0.50)]), 0.62, Color("fbf6ea"))
	boat.box(Vector3(0.08, 0.36, 0), Vector3(1.9, 0.09, 0.66), Color("9a6a4c"))
	boat.cylinder(Vector3(0.05, 1.5, 0), 0.045, 2.3, Color("9a6a4c"), Vector3.ZERO, 8)
	boat.extrude(PackedVector2Array([Vector2(0.12, 0.62), Vector2(1.02, 0.66), Vector2(0.12, 2.50)]), 0.05,
		Color("fdf8ec"))
	boat.extrude(PackedVector2Array([Vector2(-0.02, 0.62), Vector2(-0.02, 2.30), Vector2(-0.78, 0.66)]), 0.05,
		sail)
	mesh.stamp(boat, Transform3D(Basis.from_scale(Vector3.ONE * size), at))


# --------------------------------------------------------------------------
# The Night Market
# --------------------------------------------------------------------------


static func _market_far(mesh: MeshBuilder, glow: MeshBuilder) -> void:
	for layer in 2:
		var count := 8 if layer == 0 else 7
		for block in count:
			var x := (block + 0.5) * TILE / count + layer * 1.7
			var tall := (9.4 if layer == 0 else 5.6) + float((block * 53 + layer * 17) % 6) * 1.05
			var tone := Color("524880") if layer == 0 else Color("3e3666")
			var z := -4.0 + layer * 3.0
			mesh.box(Vector3(x, tall * 0.5, z), Vector3(3.7, tall, 2.0), tone)
			match block % 4:
				1:
					mesh.box(Vector3(x, tall + 0.5, z), Vector3(2.2, 1.0, 1.6), tone)
				2:
					mesh.cylinder(Vector3(x, tall + 0.8, z), 0.9, 1.6, tone, Vector3.ZERO, 6, 0.1)
				3:
					mesh.cylinder(Vector3(x, tall + 0.9, z), 0.05, 1.8, tone, Vector3.ZERO, 5)
					glow.ellipsoid(Vector3(x, tall + 1.8, z), Vector3.ONE * 0.20, Color("ff7a6a"), 6)
			if layer == 0:
				continue
			for floor_index in int(tall / 1.3) - 1:
				for window in 3:
					var pick := absi(hash(block * 131 + floor_index * 17 + window)) % 8
					if pick < 3:
						glow.box(Vector3(x - 1.05 + window * 1.05, 1.5 + floor_index * 1.3, z + 1.02),
							Vector3(0.44, 0.58, 0.03),
							[Color("d9a75f"), Color("c98a5a"), Color("8f8ac0")][pick])


static func _market_middle(mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder) -> void:
	var cloths: Array[Color] = [Color("c25a80"), Color("4a8ea6"), Color("d38c55"), Color("8a69ba")]
	const STALLS := 8
	for stall in STALLS:
		var x := (stall + 0.5) * TILE / STALLS
		var cloth := cloths[stall % 4]
		mesh.box(Vector3(x, 0.50, 0), Vector3(3.3, 1.0, 1.0), Color("6a4a4c"))
		mesh.box(Vector3(x, 1.55, -0.45), Vector3(3.3, 1.2, 0.08), Color("5a3c44"))
		glow.box(Vector3(x, 1.52, -0.38), Vector3(3.0, 0.86, 0.04), Color("e0a45a"))
		for ware in 6:
			mesh.ellipsoid(Vector3(x - 1.25 + ware * 0.5, 1.10, 0.15), Vector3(0.42, 0.34, 0.36),
				[Color("d9634f"), Color("8fae5a"), Color("e0b04f")][(ware + stall) % 3], 8)
		for post: float in [-1.6, 1.6]:
			mesh.box(Vector3(x + post, 1.25, 0.35), Vector3(0.09, 2.5, 0.09), Color("54383f"))
		for stripe in 8:
			var tone := cloth if stripe % 2 == 0 else Color("e6d3c0")
			var at := x - 1.80 + (stripe + 0.5) * 0.45
			mesh.box(Vector3(at, 2.56, 0.15), Vector3(0.45, 0.07, 1.5), tone, Vector3(0.30, 0, 0))
			mesh.ellipsoid(Vector3(at, 2.32, 0.86), Vector3(0.45, 0.32, 0.05), tone, 8)
		var lamp := Vector3(x + (0.7 if stall % 2 == 0 else -0.7), 1.95, 0.75)
		glow.ellipsoid(lamp, Vector3(0.32, 0.40, 0.32),
			[BiomeProps.LANTERN, BiomeProps.LANTERN_RED][stall % 2], 12)
		halo.halo(lamp + Vector3(0, 0, 0.4), 1.5, BiomeProps.LANTERN, 0.30)
		# People, out of focus: heads and shoulders at the counters.
		if stall % 2 == 0:
			for body in 2:
				var person := Vector3(x - 0.9 + body * 1.1, 0, 1.1)
				var coat: Color = [Color("5f7fa8"), Color("a8607a"), Color("6f9a80")][(stall + body) % 3]
				mesh.tube(PackedVector3Array([person + Vector3(0, 0.05, 0), person + Vector3(0, 0.75, 0),
					person + Vector3(0, 1.15, 0)]), PackedVector2Array([Vector2(0.26, 0.22), Vector2(0.27, 0.22),
					Vector2(0.17, 0.16)]), PackedColorArray([coat]), 10, 2)
				mesh.ellipsoid(person + Vector3(0, 1.52, 0), Vector3.ONE * 0.40, Color("b98a72"), 12)
				mesh.ellipsoid(person + Vector3(0, 1.60, -0.04), Vector3(0.44, 0.36, 0.42), Color("3c2a33"), 12)
