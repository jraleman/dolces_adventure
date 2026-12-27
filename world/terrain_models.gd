extends RefCounted

## The ground she runs on, dressed per biome: lawn over earth, paving over
## brick, boards over timber, cobbles over cut stone (DESIGN §5.3, §7.1).
##
## `bake()` draws exactly the tiles in the grid and never invents one. The top
## of every cap is the physical surface itself, so paws rest on the lawn rather
## than in it, and nothing taller than a grass blade stands in the lane she
## runs along. Each tile is a prefab built once and stamped, because chunks are
## baked while the run is moving.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const ChunkLibrary = preload("res://games/dolces_adventure/chunk_library.gd")
const FoodModels = preload("res://games/dolces_adventure/world/food_models.gd")

const Biome = ChunkLibrary.Biome
const FRONT := Art.GROUND_DEPTH * 0.5
## How far the soil runs below the deepest row, past any frame's bottom edge.
const BEDROCK_TILES := 24.0
const CAP := 0.11
## Variants of each prefab, chosen by column so a seed always looks the same.
const VARIANTS := 4
## The pond and the sea lie this far below the bank, in metres.
const WATER_DROP := 0.62

static var _prefabs: Dictionary[String, MeshBuilder] = {}


## Everything solid or standable in `width` columns from `first`.
static func bake(
	mesh: MeshBuilder, grid: Grid, first: int, width: int, biome: int, colours: Dictionary
) -> void:
	var size := Grid.TILE * Art.WORLD_SCALE
	for column in range(first, first + width):
		var open := true
		var buried := 0
		for row in grid.bottom_row + 1:
			var cell := Vector2i(column, row)
			var kind := grid.tile(cell)
			var centre := Art.world_point((Vector2(cell) + Vector2(0.5, 0.5)) * Grid.TILE)
			match kind:
				Grid.EMPTY:
					buried = 0
				Grid.ONE_WAY:
					_platform(mesh, grid, cell, centre + Vector3(0, size * 0.5, 0), biome, colours)
				Grid.LUNCHBOX, Grid.EMPTY_BOX:
					FoodModels.lunchbox(mesh, centre, size * 0.92, kind == Grid.EMPTY_BOX)
				_:
					if row >= ChunkLibrary.SEAM_ROW:
						open = false
					if grid.is_slope(cell):
						_slope(mesh, grid, cell, biome, colours)
						buried = 1
						continue
					_block(mesh, grid, cell, centre, buried, biome, colours)
					buried += 1
					if row == grid.bottom_row:
						# The ground carries on below the frame, so a pit reads as
						# a hole rather than a gap onto sky.
						_bedrock(mesh, centre - Vector3(0, size * 0.5, 0), size, buried, colours)
		if open:
			_pit(mesh, grid, column, size, biome, colours)


## Every prefab `biome` can ask for, as calls that each build one of them, so a
## view can spread the work over the countdown instead of the biome's first frame.
static func warm_up(biome: int, colours: Dictionary) -> Array[Callable]:
	var jobs: Array[Callable] = []
	for variant in VARIANTS:
		for depth in 3:
			jobs.append(_face.bind(biome, depth, variant, colours))
		for mown: bool in [false, true]:
			jobs.append(_cap.bind(biome, variant, mown, colours))
		if biome == Biome.PARK or biome == Biome.PIER:
			jobs.append(_water.bind(biome, variant, colours))
	for side: int in [-1, 1]:
		jobs.append(_cap_end.bind(biome, side, colours))
	return jobs


static func _variant(column: int, salt: int) -> int:
	return absi(hash([column, salt])) % VARIANTS


## A shade for soil `depth` tiles down: rich at the top, quiet further down so
## the course, not its foundations, holds the eye.
static func _earth(colours: Dictionary, depth: float) -> Color:
	var top: Color = colours["soil"]
	var deep: Color = colours["soil_dark"]
	return top.lerp(deep, clampf(depth / 2.0, 0.0, 1.0)) \
		.darkened(clampf((depth - 2.0) * 0.10, 0.0, 0.55))


static func _block(
	mesh: MeshBuilder, grid: Grid, cell: Vector2i, centre: Vector3, buried: int, biome: int,
	colours: Dictionary
) -> void:
	var half := Grid.TILE * Art.WORLD_SCALE * 0.5
	var top_tone := _earth(colours, buried)
	var low_tone := _earth(colours, buried + 1)
	var low := centre - Vector3(0, half, 0)
	var high := centre + Vector3(0, half, 0)
	var x := Vector3(half, 0, 0)
	var z := Vector3(0, 0, FRONT)
	mesh.shaded_quad(low - x + z, low + x + z, high + x + z, high - x + z, low_tone, top_tone)
	for side: int in [-1, 1]:
		if grid.is_solid(cell + Vector2i(side, 0)):
			continue
		var edge := x * side
		var near := z * side
		mesh.shaded_quad(low + edge + near, low + edge - near, high + edge - near,
			high + edge + near, low_tone.darkened(0.18), top_tone.darkened(0.10))
	var above := cell + Vector2i.UP
	var capped := not grid.is_solid(above) and not grid.is_slope(above)
	mesh.stamp(_face(biome, mini(buried, 2), _variant(cell.x, cell.y), colours),
		Transform3D(Basis.IDENTITY, centre + z))
	if buried > 0 and biome <= Biome.PARK and absi(hash([cell.x, cell.y])) % 19 == 0:
		mesh.stamp(_buried_bone(), Transform3D(Basis(Vector3.BACK, cell.x * 1.7), centre + z))
	if capped:
		mesh.stamp(_cap(biome, _variant(cell.x, 11 + cell.y), posmod(cell.x, 4) < 2, colours),
			Transform3D(Basis.IDENTITY, high))
		for side: int in [-1, 1]:
			var beside := cell + Vector2i(side, 0)
			if grid.is_solid(beside) or grid.is_slope(beside):
				continue
			mesh.stamp(_cap_end(biome, side, colours), Transform3D(Basis.IDENTITY, high + x * side))


static func _bedrock(
	mesh: MeshBuilder, top: Vector3, size: float, depth: int, colours: Dictionary
) -> void:
	var half := Vector3(size * 0.5, 0, 0)
	var z := Vector3(0, 0, FRONT)
	var tone := _earth(colours, depth)
	var middle := top - Vector3(0, 5.0, 0)
	var bottom := top - Vector3(0, BEDROCK_TILES * size, 0)
	var deep := _earth(colours, depth + 5.0)
	mesh.shaded_quad(middle - half + z, middle + half + z, top + half + z, top - half + z, deep, tone)
	mesh.shaded_quad(bottom - half + z, bottom + half + z, middle + half + z, middle - half + z,
		deep, deep)
	for side: float in [-1.0, 1.0]:
		var edge := half * side
		var near := z * side
		mesh.shaded_quad(middle + edge + near, middle + edge - near, top + edge - near,
			top + edge + near, deep.darkened(0.2), tone.darkened(0.2))


## What a gap opens onto: water in the Park and on the Pier, dark earth or a
## manhole elsewhere. Always its own colour, and always below the bank.
static func _pit(
	mesh: MeshBuilder, _grid: Grid, column: int, size: float, biome: int, colours: Dictionary
) -> void:
	var lip := Art.world_point(Vector2((column + 0.5) * Grid.TILE, ChunkLibrary.SEAM_ROW * Grid.TILE))
	var half := Vector3(size * 0.5, 0, 0)
	var back := Vector3(0, 0, -FRONT)
	var pit: Color = colours["pit"]
	var floor_at := lip - Vector3(0, 7.0, 0)
	var wall_top := pit.lightened(0.10) if biome != Biome.MARKET else pit.lightened(0.06)
	mesh.shaded_quad(floor_at - half + back, floor_at + half + back, lip + half + back,
		lip - half + back, pit.darkened(0.65), wall_top)
	var bottom := floor_at - Vector3(0, BEDROCK_TILES * size, 0)
	mesh.shaded_quad(bottom - half + back, bottom + half + back, floor_at + half + back,
		floor_at - half + back, pit.darkened(0.65), pit.darkened(0.65))
	if biome == Biome.PARK or biome == Biome.PIER:
		mesh.stamp(_water(biome, _variant(column, 5), colours),
			Transform3D(Basis.IDENTITY, lip - Vector3(0, WATER_DROP, 0)))
	elif biome == Biome.STREET and column % 3 == 0:
		# A capped main on the back wall says "roadworks", not "void".
		var pipe := lip + Vector3(0, -0.95, -FRONT + 0.16)
		mesh.cylinder(pipe, 0.17, 0.30, Color("7f8891"), Vector3(PI / 2, 0, 0), 16)
		mesh.cylinder(pipe + Vector3(0, 0, 0.15), 0.115, 0.02, Color("2a2b30"), Vector3(PI / 2, 0, 0), 16)


static func _water(biome: int, variant: int, colours: Dictionary) -> MeshBuilder:
	var key := "water_%d_%d" % [biome, variant]
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var deep: Color = colours["pit"]
	var light := deep.lightened(0.28)
	var foam := Color("e6f6f7")
	mesh.shaded_quad(Vector3(-0.5, 0, FRONT - 0.04), Vector3(0.5, 0, FRONT - 0.04),
		Vector3(0.5, 0, -FRONT), Vector3(-0.5, 0, -FRONT), light, deep.lightened(0.10))
	mesh.shaded_quad(Vector3(-0.5, -6.4, FRONT - 0.04), Vector3(0.5, -6.4, FRONT - 0.04),
		Vector3(0.5, 0, FRONT - 0.04), Vector3(-0.5, 0, FRONT - 0.04), deep.darkened(0.45), deep)
	for ripple in 4:
		var x := -0.30 + 0.62 * fposmod(ripple * 0.37 + variant * 0.23, 1.0)
		mesh.ellipsoid(Vector3(x, 0.004, 1.05 - ripple * 0.62),
			Vector3(0.34 - 0.05 * ripple, 0.010, 0.045), foam, 8)
	mesh.box(Vector3(0, -0.012, FRONT - 0.03), Vector3(1.0, 0.030, 0.02), foam)
	if biome == Biome.PARK and variant == 1:
		for pad: Vector3 in [Vector3(-0.12, 0.012, -0.55), Vector3(0.20, 0.012, 0.35)]:
			mesh.cylinder(pad, 0.17, 0.018, Color("58a05a"), Vector3.ZERO, 14)
			mesh.ellipsoid(pad + Vector3(0.03, 0.05, 0), Vector3(0.10, 0.08, 0.10), Color("f3b4c4"), 8)
	mesh.trim(Art.VIEWS)
	_prefabs[key] = mesh
	return mesh


# --------------------------------------------------------------------------
# Faces: what the cut-away front of the ground shows
# --------------------------------------------------------------------------


static func _face(biome: int, depth: int, variant: int, colours: Dictionary) -> MeshBuilder:
	var key := "face_%d_%d_%d" % [biome, depth, variant]
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var tone := _earth(colours, depth + 0.5)
	match biome:
		Biome.STREET:
			# Brick courses, each brick its own shade, standing off dark mortar.
			for course in 4:
				var y := -0.375 + course * 0.25
				for brick in 2:
					var x := -0.25 + brick * 0.5 + (0.125 if course % 2 == 0 else -0.125)
					var shade := 0.045 * sin(variant * 2.1 + course * 3.7 + brick * 5.3)
					var color := tone.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
					var left := maxf(x - 0.235, -0.5)
					var right := minf(x + 0.235, 0.5)
					mesh.box(Vector3((left + right) * 0.5, y, 0.012),
						Vector3(right - left, 0.215, 0.036), color)
					if course % 2 == 1 and brick == 0:
						mesh.box(Vector3(0.44, y, 0.012), Vector3(0.12, 0.215, 0.036), tone)
		Biome.PIER:
			# Weathered boards on the piles, bolted at the seams.
			for board in 3:
				var y := -0.333 + board * 0.333
				var shade := 0.035 * sin(variant * 1.7 + board * 2.9)
				mesh.box(Vector3(0, y, 0.014), Vector3(1.0, 0.300, 0.040),
					tone.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0)))
				mesh.box(Vector3(0.1 * sin(variant + board * 2.0), y - 0.04, 0.036),
					Vector3(0.45, 0.012, 0.004), tone.darkened(0.16))
			if variant % 2 == 0:
				mesh.box(Vector3(0, 0, 0.05), Vector3(0.20, 1.0, 0.09), tone.darkened(0.20))
				for bolt: float in [-0.333, 0.0, 0.333]:
					mesh.stud(Vector3(0, bolt, 0.096), Vector3(0.055, 0.055, 0.03), Color("6c625c"), 8)
		Biome.MARKET:
			# Big dressed stones, staggered tile by tile.
			var split := 0.5 if variant % 2 == 0 else 0.36
			for course in 2:
				var y := -0.25 + course * 0.5
				var cut := split if course == 0 else 1.0 - split
				var shade := 0.06 * sin(variant * 2.3 + course * 4.1)
				var color := tone.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
				for stone in 2:
					var wide := (cut if stone == 0 else 1.0 - cut) - 0.03
					var at := Vector3(-0.5 + cut * 0.5 if stone == 0 else cut * 0.5, y, 0.006)
					# Rubbed edges near the surface; plain blocks further down.
					if depth == 0:
						mesh.rounded_box(at, Vector3(wide, 0.465, 0.06), 0.025, color.darkened(0.06 * stone))
					else:
						mesh.box(at, Vector3(wide, 0.465, 0.06), color.darkened(0.06 * stone))
		_:
			_earth_face(mesh, depth, variant, tone)
	mesh.trim(Art.VIEWS)
	_prefabs[key] = mesh
	return mesh


## Pebbles, roots and now and then something a dog would rather have dug up.
static func _earth_face(mesh: MeshBuilder, depth: int, variant: int, tone: Color) -> void:
	for pebble in 5 - depth:
		var spin := pebble * 2.4 + variant * 1.3
		var x := 0.40 * sin(spin * 1.7)
		var y := 0.34 * cos(spin * 2.3) - (0.08 if depth == 0 else 0.0)
		var girth := 0.075 + 0.045 * absf(sin(spin))
		mesh.stud(Vector3(x, y, 0.004), Vector3(girth * 1.4, girth, 0.05),
			tone.lightened(0.16) if pebble % 2 == 0 else tone.darkened(0.16), 8, spin)
	if depth == 0 and variant == 2:
		for root in 3:
			mesh.tube(PackedVector3Array([
				Vector3(-0.2 + root * 0.16, 0.42, 0.005), Vector3(-0.16 + root * 0.19, 0.24, 0.012),
				Vector3(-0.22 + root * 0.24, 0.06 - root * 0.05, 0.005),
			]), PackedVector2Array([Vector2(0.020, 0.018), Vector2(0.013, 0.012), Vector2(0.005, 0.005)]),
				PackedColorArray([tone.lightened(0.22)]), 6, 2)


static func _buried_bone() -> MeshBuilder:
	if _prefabs.has("bone"):
		return _prefabs["bone"]
	var mesh := MeshBuilder.new()
	var bone := Color("d9c9aa")
	mesh.beam(Vector3(-0.11, 0, 0.02), Vector3(0.11, 0, 0.02), 0.040, bone)
	for end: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			mesh.ellipsoid(Vector3(0.12 * end, 0.026 * side, 0.02), Vector3(0.062, 0.060, 0.045), bone, 8)
	_prefabs["bone"] = mesh
	return mesh


# --------------------------------------------------------------------------
# Caps: what she runs on
# --------------------------------------------------------------------------


static func _cap(biome: int, variant: int, mown: bool, colours: Dictionary) -> MeshBuilder:
	var key := "cap_%d_%d_%s" % [biome, variant, mown]
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var top: Color = colours["top"]
	match biome:
		Biome.STREET:
			_paving(mesh, variant, top)
		Biome.PIER:
			_decking(mesh, variant, top)
		Biome.MARKET:
			_cobbles(mesh, variant, top)
		_:
			_lawn(mesh, variant, mown, top)
	mesh.trim(Art.VIEWS)
	_prefabs[key] = mesh
	return mesh


## Mown turf that rolls over the edge. The stripes are what makes speed read
## on a plain lawn, now that the soil below no longer has to.
static func _lawn(mesh: MeshBuilder, variant: int, mown: bool, top: Color) -> void:
	var stripe := top.lightened(0.035) if mown else top.darkened(0.03)
	var edge := top.darkened(0.16)
	mesh.shaded_quad(Vector3(-0.5, 0, FRONT), Vector3(0.5, 0, FRONT), Vector3(0.5, 0, -FRONT),
		Vector3(-0.5, 0, -FRONT), stripe, stripe.darkened(0.07))
	mesh.shaded_quad(Vector3(-0.5, -CAP, FRONT + 0.045), Vector3(0.5, -CAP, FRONT + 0.045),
		Vector3(0.5, -0.02, FRONT + 0.045), Vector3(-0.5, -0.02, FRONT + 0.045), edge, stripe)
	mesh.quad(Vector3(-0.5, -0.02, FRONT + 0.045), Vector3(0.5, -0.02, FRONT + 0.045),
		Vector3(0.5, 0, FRONT), Vector3(-0.5, 0, FRONT), stripe.lightened(0.10))
	for drip in 7:
		var x := -0.43 + drip * 0.143
		var long := 0.075 + 0.055 * absf(sin(drip * 2.1 + variant * 1.9))
		mesh.stud(Vector3(x, -CAP + 0.012, FRONT + 0.012), Vector3(0.165, long * 2.0, 0.075),
			edge if drip % 2 == 0 else edge.lightened(0.05), 8)
	# Blades stand along both edges and never in the lane she runs down.
	for blade in 9:
		var spin := blade * 2.4 + variant * 1.7
		var near := blade % 3 == 0
		var z := FRONT - 0.03 - 0.10 * absf(sin(spin)) if near else -0.55 - 0.85 * absf(sin(spin * 1.3))
		var tall := 0.075 + 0.055 * absf(cos(spin))
		var root := Vector3(0.46 * sin(spin * 1.9), 0, z)
		mesh.triangle(root + Vector3(-0.018, 0, 0.004), root + Vector3(0.018, 0, 0.004),
			root + Vector3(tall * 0.30 * cos(spin), tall, 0),
			top.lightened(0.10) if blade % 2 == 0 else top.darkened(0.10))
	if variant == 1:
		for bloom: Vector3 in [Vector3(-0.22, 0.075, -0.85), Vector3(0.27, 0.065, -1.15)]:
			mesh.cylinder(bloom - Vector3(0, 0.035, 0), 0.007, 0.07, top.darkened(0.2), Vector3.ZERO, 4)
			for petal in 5:
				var turn := TAU * petal / 5.0
				mesh.stud(bloom + Vector3(cos(turn) * 0.030, sin(turn) * 0.030, 0),
					Vector3(0.042, 0.042, 0.016), Color("fdf8ec"), 6)
			mesh.stud(bloom + Vector3(0, 0, 0.010), Vector3(0.036, 0.036, 0.02), Art.MUSTARD, 6)


static func _paving(mesh: MeshBuilder, variant: int, top: Color) -> void:
	mesh.quad(Vector3(-0.5, -0.025, FRONT), Vector3(0.5, -0.025, FRONT),
		Vector3(0.5, -0.025, -FRONT), Vector3(-0.5, -0.025, -FRONT), top.darkened(0.30))
	for row in 3:
		var shade := 0.055 * sin(variant * 2.2 + row * 2.7)
		var color := top.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		mesh.box(Vector3(0, -0.030, 0.76 - row * 0.93), Vector3(0.972, 0.060, 0.902), color)
	# A granite kerb, rounded where wheels have rubbed it.
	mesh.rounded_box(Vector3(0, -CAP * 0.5 - 0.02, FRONT - 0.09), Vector3(0.985, CAP + 0.04, 0.32),
		0.035, top.lightened(0.20))


static func _decking(mesh: MeshBuilder, variant: int, top: Color) -> void:
	mesh.quad(Vector3(-0.5, -0.05, FRONT), Vector3(0.5, -0.05, FRONT),
		Vector3(0.5, -0.05, -FRONT), Vector3(-0.5, -0.05, -FRONT), top.darkened(0.55))
	for plank in 4:
		var x := -0.375 + plank * 0.25
		var shade := 0.10 * sin(variant * 2.6 + plank * 3.1)
		var color := top.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		mesh.box(Vector3(x, -0.045, 0.035), Vector3(0.228, 0.090, Art.GROUND_DEPTH + 0.13), color)
		for nail: float in [FRONT - 0.05, -FRONT + 0.25]:
			mesh.cylinder(Vector3(x, 0.001, nail), 0.016, 0.004, Color("70665f"), Vector3.ZERO, 6)
	mesh.box(Vector3(0, -CAP - 0.035, FRONT + 0.02), Vector3(1.0, 0.075, 0.06), top.darkened(0.30))


static func _cobbles(mesh: MeshBuilder, variant: int, top: Color) -> void:
	mesh.quad(Vector3(-0.5, -0.035, FRONT + 0.03), Vector3(0.5, -0.035, FRONT + 0.03),
		Vector3(0.5, -0.035, -FRONT), Vector3(-0.5, -0.035, -FRONT), top.darkened(0.42))
	for row in 9:
		var z := FRONT - 0.14 - row * 0.335
		var shift := 0.125 if row % 2 == 0 else 0.0
		for stone in 4:
			var shade := 0.11 * sin(variant * 1.9 + row * 2.3 + stone * 4.7)
			var color := top.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
			# Only their tops show, so that is all of a cobble there is.
			var x := -0.4375 + stone * 0.25 + shift
			mesh.shaded_quad(Vector3(x - 0.111, 0, z + 0.152), Vector3(x + 0.111, 0, z + 0.152),
				Vector3(x + 0.111, 0, z - 0.152), Vector3(x - 0.111, 0, z - 0.152),
				color, color.lightened(0.05))
	mesh.rounded_box(Vector3(0, -CAP * 0.5 - 0.015, FRONT - 0.005), Vector3(0.98, CAP + 0.03, 0.12),
		0.03, top.lightened(0.10))


## Turns the cap round an exposed end, so a bank is not sliced off square.
static func _cap_end(biome: int, side: int, colours: Dictionary) -> MeshBuilder:
	var key := "end_%d_%d" % [biome, side]
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var top: Color = colours["top"]
	if biome == Biome.BACKYARD or biome == Biome.PARK:
		for drip in 9:
			var z := FRONT - 0.10 - drip * 0.35
			# Hung from the surface, never above it: she lands on this edge.
			var long := 0.18 + 0.08 * absf(sin(drip * 2.3))
			mesh.ellipsoid(Vector3(0.004 * side, -0.004 - long * 0.5, z), Vector3(0.075, long, 0.38),
				top.darkened(0.16), 8)
	else:
		mesh.box(Vector3(0.012 * side, -CAP * 0.5, 0.0),
			Vector3(0.024, CAP, Art.GROUND_DEPTH), top.darkened(0.18))
	mesh.trim(Art.VIEWS)
	_prefabs[key] = mesh
	return mesh


# --------------------------------------------------------------------------
# Slopes and platforms
# --------------------------------------------------------------------------


static func _slope(
	mesh: MeshBuilder, grid: Grid, cell: Vector2i, biome: int, colours: Dictionary
) -> void:
	var left := Art.world_point(Vector2(cell.x * Grid.TILE, grid.surface_y(cell, cell.x * Grid.TILE)))
	var right := Art.world_point(Vector2((cell.x + 1) * Grid.TILE,
		grid.surface_y(cell, (cell.x + 1) * Grid.TILE)))
	var bottom := Art.world_point(Vector2(cell) * Grid.TILE + Vector2(0, Grid.TILE)).y
	var high := right if grid.tile(cell) == Grid.SLOPE_UP else left
	var top: Color = colours["top"]
	mesh.extrude(PackedVector2Array([
		Vector2(left.x, bottom), Vector2(right.x, bottom), Vector2(high.x, high.y),
	]), Art.GROUND_DEPTH, _earth(colours, 0.35))
	var stripe := top.lightened(0.035) if posmod(cell.x, 4) < 2 else top.darkened(0.03)
	var front := Vector3(0, 0, FRONT)
	mesh.shaded_quad(left + front, right + front, right - front, left - front, stripe,
		stripe.darkened(0.07))
	# The same lip as the flat, following the incline.
	var proud := front + Vector3(0, 0, 0.045)
	var under := Vector3(0, CAP, 0)
	mesh.shaded_quad(left + proud - under, right + proud - under, right + proud, left + proud,
		top.darkened(0.16), stripe)
	mesh.quad(left + proud, right + proud, right + front, left + front, stripe.lightened(0.10))
	if biome == Biome.BACKYARD or biome == Biome.PARK:
		for drip in 7:
			var at := left.lerp(right, (drip + 0.5) / 7.0)
			var long := 0.15 + 0.09 * absf(sin(drip * 2.1 + cell.x))
			mesh.stud(at + front + Vector3(0, -CAP, 0.012), Vector3(0.165, long, 0.075),
				top.darkened(0.16), 8)


## A platform she can jump up through: a shelf in the Backyard, a log in the
## Park, awnings on the Street and at the Market, a slung deck on the Pier.
static func _platform(
	mesh: MeshBuilder, grid: Grid, cell: Vector2i, top: Vector3, biome: int, colours: Dictionary
) -> void:
	var left := grid.tile(cell + Vector2i.LEFT) != Grid.ONE_WAY
	var right := grid.tile(cell + Vector2i.RIGHT) != Grid.ONE_WAY
	mesh.stamp(_platform_prefab(biome, cell.x % 2 == 0, left, right, colours),
		Transform3D(Basis.IDENTITY, top))


static func _platform_prefab(
	biome: int, even: bool, left: bool, right: bool, colours: Dictionary
) -> MeshBuilder:
	var key := "platform_%d_%s_%s_%s" % [biome, even, left, right]
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var plank: Color = colours["plank"]
	const DEPTH := Art.GROUND_DEPTH * 0.6
	var near := DEPTH * 0.5
	match biome:
		Biome.STREET, Biome.MARKET:
			# A striped awning: flat on top, scalloped valance hanging in front.
			var cloth: Color = colours["awning"]
			for stripe in 4:
				var color := cloth if stripe % 2 == 0 else Color("fbf3e2")
				var x := -0.375 + stripe * 0.25
				mesh.box(Vector3(x, -0.030, 0), Vector3(0.25, 0.060, DEPTH), color)
				mesh.box(Vector3(x, -0.120, near + 0.015), Vector3(0.25, 0.150, 0.030), color.darkened(0.06))
				mesh.stud(Vector3(x, -0.195, near + 0.020), Vector3(0.25, 0.170, 0.030),
					color.darkened(0.06), 14)
			mesh.box(Vector3(0, -0.085, -near + 0.06), Vector3(1.0, 0.07, 0.07), plank.darkened(0.25))
		Biome.PARK:
			# Half a trunk, flat side up, its rings showing at both ends.
			mesh.box(Vector3(0, -0.020, 0), Vector3(1.0, 0.040, DEPTH), plank.lightened(0.16))
			mesh.cylinder(Vector3(0, -0.035, near - 0.14), 0.150, 1.0, plank.darkened(0.12),
				Vector3(0, 0, PI / 2), 14)
			mesh.box(Vector3(0, -0.100, -0.1), Vector3(1.0, 0.120, DEPTH - 0.3), plank.darkened(0.25))
			for moss: float in [-0.28, 0.16]:
				mesh.ellipsoid(Vector3(moss + (0.1 if even else 0.0), -0.012, near - 0.06),
					Vector3(0.26, 0.05, 0.16), Color("7fb554"), 8)
		_:
			for board in 3:
				var z := -DEPTH / 3.0 + board * DEPTH / 3.0
				var shade := 0.05 * sin(board * 2.7 + (1.0 if even else 0.0))
				mesh.rounded_box(Vector3(0, -0.045, z), Vector3(1.0, 0.090, DEPTH / 3.0 - 0.02), 0.018,
					plank.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0)))
			for brace: float in [-0.32, 0.32]:
				mesh.box(Vector3(brace, -0.115, 0), Vector3(0.09, 0.055, DEPTH - 0.1), plank.darkened(0.28))
	for side: float in [-1.0, 1.0]:
		if not (left if side < 0.0 else right):
			continue
		if biome == Biome.PARK:
			for ring in 3:
				mesh.cylinder(Vector3(0.500 * side + 0.004 * side * ring, -0.035, near - 0.14),
					0.150 - ring * 0.045, 0.012,
					plank.lightened(0.25) if ring % 2 == 0 else plank.darkened(0.05), Vector3(0, 0, PI / 2), 14)
		elif biome == Biome.PIER:
			for loop: float in [0.34, 0.40]:
				mesh.torus(Vector3(loop * side, -0.05, near + 0.01), 0.035, 0.070, Color("efe2c4"),
					Vector3(PI / 2, 0, 0), Vector3.ONE, 12)
		elif biome == Biome.BACKYARD:
			mesh.rounded_box(Vector3(0.485 * side, -0.050, 0), Vector3(0.06, 0.13, DEPTH + 0.04), 0.02,
				plank.darkened(0.18))
	mesh.trim(Art.SIGHTLINES)
	_prefabs[key] = mesh
	return mesh
