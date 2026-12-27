extends RefCounted

## What each biome looks like: its palette, the props behind the playfield, its
## gate and its finish (DESIGN §5.3, §7.1). The ground itself is
## `terrain_models.gd`; the layers further back are `backdrops.gd`.
##
## Every prop is a prefab stamped into a batched, vertex-coloured mesh. Props
## stand behind the playfield, never in front of Dolce, and are placed by
## column so the same seed always dresses the same run. Big props are dealt one
## to a stretch rather than rolled per column, so two can never overlap, and
## only where the ground under them is level. Lanterns and lit windows go into a
## "glow" mesh that stays bright at night, and their light into a "halo" one.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const ChunkLibrary = preload("res://games/dolces_adventure/chunk_library.gd")
const Greenery = preload("res://games/dolces_adventure/world/greenery.gd")

## Props stand this far behind the playfield, on the back of the ground.
const PROP_DEPTH := -1.15
## The far ground beyond the playfield's back edge lies a little lower.
const BEYOND := -0.08

const WHITE := Color("f7f3ea")
const STONE := Color("a9a49a")
const STEEL := Color("7b8592")
const IRON := Color("3f4650")
const SEA := Color("5fb2ca")
const LANTERN := Color("ffd27a")
const LANTERN_RED := Color("ff8484")
const GLASS := Color("9fd0e0")

## Ground, soil, pits, platforms and sky per biome. A pit's back wall is the
## biome's water or darkness, so pond pits and manholes read as what they are.
## `far` is the land beyond the playfield; `halo` how strongly lamps bloom by
## day, and `night` marks a biome that is always dark.
const PALETTES := {
	ChunkLibrary.Biome.BACKYARD: {
		"top": Greenery.TURF, "soil": Greenery.SOIL, "soil_dark": Color("7f5341"),
		"pit": Color("573831"), "plank": Color("d6a26c"), "far": Color("a2d07c"),
		"awning": Color("e8706c"),
		"sky": {"top": Color("6cb7e6"), "horizon": Color("ffe4d6"), "ground": Color("bcd6a4"),
			"ambient": Color("d9d8e2"), "sun": Color("ffeacb"), "fill": Color("c6daf0")},
	},
	ChunkLibrary.Biome.PARK: {
		"top": Color("6fb864"), "soil": Color("9a7056"), "soil_dark": Color("694a3b"),
		"pit": Color("4c9cb8"), "plank": Color("a97a54"), "far": Color("8ac477"),
		"awning": Color("e8706c"),
		"sky": {"top": Color("76c0e8"), "horizon": Color("fdeedf"), "ground": Color("a2c88d"),
			"ambient": Color("d5dcdc"), "sun": Color("fff0d2"), "fill": Color("cbe0ee")},
	},
	ChunkLibrary.Biome.STREET: {
		"top": Color("c8bdb3"), "soil": Color("bb7a69"), "soil_dark": Color("83534b"),
		"pit": Color("32303d"), "plank": Color("9497a6"), "far": Color("82839a"),
		"awning": Color("4a9fae"),
		"sky": {"top": Color("86bde6"), "horizon": Color("ffe2d4"), "ground": Color("b5aca9"),
			"ambient": Color("d6d3df"), "sun": Color("fff0dc"), "fill": Color("cdd6e8")},
	},
	ChunkLibrary.Biome.PIER: {
		"top": Color("d0a67a"), "soil": Color("b08161"), "soil_dark": Color("705244"),
		"pit": Color("3b8fb0"), "plank": Color("dcb287"), "far": SEA,
		"awning": Color("ea7d70"),
		"sky": {"top": Color("8a9ee0"), "horizon": Color("ffc2ae"), "ground": Color("8dbcd2"),
			"ambient": Color("dfd2e0"), "sun": Color("ffd8b2"), "fill": Color("bcc8f0")},
	},
	ChunkLibrary.Biome.MARKET: {
		"top": Color("89759b"), "soil": Color("65557f"), "soil_dark": Color("403557"),
		"pit": Color("1d182b"), "plank": Color("b26c4c"), "far": Color("5b4e76"),
		"awning": Color("cf5a78"), "halo": 1.0,
		"sky": {"top": Color("232b62"), "horizon": Color("a0628f"), "ground": Color("2f2c42"),
			"ambient": Color("a79dd6"), "sun": Color("bcc0f4"), "fill": Color("9586d0"),
			"sun_energy": 0.62, "ambient_energy": 0.92, "night": 1.0},
	},
}

static var _prefabs: Dictionary[String, MeshBuilder] = {}


static func palette(biome: int) -> Dictionary:
	return PALETTES.get(biome, PALETTES[ChunkLibrary.Biome.BACKYARD])


## The land (or sea) between the playfield and the backdrop, so the backdrop
## stands on something instead of floating above the playfield's back edge.
static func far_ground(biome: int) -> Color:
	return palette(biome)["far"]


## A stable pseudo-random number in [0, 1) for a column, so props never move
## between runs of the same seed.
static func _roll(column: int, salt: int) -> float:
	return float(absi(hash([column, salt])) % 1000) / 1000.0


## Deals one column out of every `every` a big prop: a number in [0, 1) when it
## is this one, or -1. Two dealt props are always at least two columns apart.
static func _deal(column: int, every: int, salt: int) -> float:
	var stretch := floori(float(column) / every)
	var chosen := stretch * every + 1 + int(_roll(stretch, salt) * (every - 2))
	return _roll(stretch, salt + 57) if column == chosen else -1.0


## The props behind `width` columns from `first`: `{lit, glow, halo}` meshes. A
## gate chunk adds its "Welcome to" sign; `goal_x`, when it falls in this chunk,
## adds a stage's finish.
static func props(
	grid: Grid, biome: int, first: int, width: int, gate: bool, goal_x := INF
) -> Dictionary:
	var lit := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var halo := MeshBuilder.new()
	var has_goal := is_finite(goal_x) and goal_x >= first * Grid.TILE \
		and goal_x < (first + width) * Grid.TILE
	for column in range(first, first + width):
		var seam := Art.world_point(Vector2((column + 0.5) * Grid.TILE,
			ChunkLibrary.SEAM_ROW * Grid.TILE))
		_beyond(lit, glow, halo, biome, column, seam + Vector3(0, BEYOND, 0))
		var top := _top_row(grid, column)
		if top < 0:
			continue
		# The gate and the finish are set pieces: nothing else crowds them.
		if (gate and column - first >= 5 and column - first <= 11) \
				or (has_goal and absf((column + 0.5) * Grid.TILE - goal_x) < 5.5 * Grid.TILE):
			continue
		var base := Art.world_point(Vector2((column + 0.5) * Grid.TILE, top * Grid.TILE), PROP_DEPTH)
		var on_seam := top == ChunkLibrary.SEAM_ROW
		match biome:
			ChunkLibrary.Biome.BACKYARD:
				_backyard(lit, grid, base, column, on_seam)
			ChunkLibrary.Biome.PARK:
				_park(lit, glow, halo, grid, base, column)
			ChunkLibrary.Biome.STREET:
				_street(lit, glow, halo, grid, base, column)
			ChunkLibrary.Biome.PIER:
				_pier(lit, glow, halo, grid, base, column, on_seam)
			ChunkLibrary.Biome.MARKET:
				_market(lit, glow, halo, grid, base, column)
	if gate:
		var at := Art.world_point(Vector2((first + 8.0) * Grid.TILE,
			ChunkLibrary.SEAM_ROW * Grid.TILE), PROP_DEPTH - 0.1)
		_gate(lit, glow, halo, at, biome)
	if has_goal:
		var finish := Art.world_point(Vector2(goal_x, ChunkLibrary.SEAM_ROW * Grid.TILE), -0.9)
		_goal(lit, glow, halo, finish, biome)
	# Baked mid-run: skipping the index saves the only slow step left.
	return {"lit": lit.finish(false), "glow": glow.finish(false), "halo": halo.finish(false)}


## The dearer prefabs `biome` can ask for, as calls that each build one of
## them; see `terrain_models.gd`'s `warm_up()`.
static func warm_up(biome: int) -> Array[Callable]:
	var jobs: Array[Callable] = [_gate_prefab.bind(biome)]
	match biome:
		ChunkLibrary.Biome.BACKYARD:
			jobs.append_array([_kennel, Greenery.sunflowers, _picket_fence, _tuft, _ball])
			for variant in 4:
				jobs.append(Greenery.flower_pot.bind(variant))
		ChunkLibrary.Biome.PARK:
			jobs.append_array([_bench, _park_lamp, _rocks, _mushrooms, _tuft])
			for variant in 6:
				jobs.append(Greenery.tree.bind(variant, Greenery.LEAF))
				jobs.append(Greenery.tree.bind(variant, Art.PETAL))
			for variant in 2:
				jobs.append(Greenery.bush.bind(variant, Greenery.LEAF_DARK))
				jobs.append(Greenery.bush.bind(variant, Greenery.LEAF))
		ChunkLibrary.Biome.STREET:
			jobs.append_array([_street_lamp, _planter, _postbox, _hydrant, _cone])
			for paint in 4:
				jobs.append(_car.bind(paint))
		ChunkLibrary.Biome.PIER:
			jobs.append_array([_railing, _crates, _telescope, _lifebuoy, _bollard, _buoy])
			for variant in 3:
				jobs.append(_parasol.bind(variant))
		ChunkLibrary.Biome.MARKET:
			jobs.append_array([_lantern_frame, _barrel, _cafe_table])
			for variant in 3:
				jobs.append(_food_truck.bind(variant))
				jobs.append(_stall.bind(variant))
	var trimmed: Array[Callable] = []
	for job in jobs:
		trimmed.append(func() -> void: (job.call() as MeshBuilder).seen(0.0, Art.SIGHTLINES))
	return trimmed


## The first row with something to stand on, or -1 over a pit.
static func _top_row(grid: Grid, column: int) -> int:
	for row in grid.bottom_row + 1:
		if grid.tile(Vector2i(column, row)) == Grid.SOLID:
			return row
	return -1


## True when the ground stays level for `reach` columns either side, so nothing
## wide is left hanging over a pit or buried in a ledge.
static func _level(grid: Grid, column: int, reach: int) -> bool:
	var top := _top_row(grid, column)
	for near in range(column - reach, column + reach + 1):
		if _top_row(grid, near) != top or grid.is_slope(Vector2i(near, top - 1)):
			return false
	return true


static func _put(mesh: MeshBuilder, prefab: MeshBuilder, at: Vector3, turn := 0.0, size := 1.0) -> void:
	mesh.stamp(prefab.seen(turn, Art.SIGHTLINES), Transform3D(Basis.from_scale(Vector3.ONE * size), at))


## One of eight ways round for things with no front, so a prefab is only ever
## turned and trimmed a handful of times.
static func _any_way(roll: float) -> float:
	return (int(roll * 1000.0) % 8) * TAU / 8.0


# --------------------------------------------------------------------------
# Beside the run
# --------------------------------------------------------------------------


static func _backyard(
	mesh: MeshBuilder, grid: Grid, base: Vector3, column: int, on_seam: bool
) -> void:
	if on_seam:
		# A picket fence runs along the whole garden.
		_put(mesh, _picket_fence(), base + Vector3(0, 0, -0.22))
	var big := _deal(column, 9, 1)
	# There is only one Dolce, so her kennel never turns up twice in a view.
	if big >= 0.0 and posmod(floori(column / 9.0), 5) == 1 and _level(grid, column, 1):
		_put(mesh, _kennel(), base + Vector3(0, 0, 0.08), -0.35)
		return
	if big >= 0.0 and big < 0.55:
		_put(mesh, Greenery.sunflowers(), base + Vector3(0, 0, 0.05))
		return
	if big >= 0.55 and _level(grid, column, 1):
		_put(mesh, Greenery.bush(column, Greenery.LEAF, Art.PETAL if big > 0.75 \
			else Color("fdf8ec")), base + Vector3(0, 0, 0.12), 0.0, 1.05)
		return
	var roll := _roll(column, 1)
	if roll < 0.13:
		_put(mesh, Greenery.flower_pot(int(roll * 1000.0)), base + Vector3(0, 0, 0.25))
	elif roll < 0.17:
		_put(mesh, _ball(), base + Vector3(0.1, 0, 0.30), _any_way(roll))


static func _park(
	mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, grid: Grid, base: Vector3, column: int
) -> void:
	var big := _deal(column, 6, 2)
	if big >= 0.0:
		if big < 0.55:
			var tint := Greenery.LEAF if big < 0.36 else Art.PETAL
			_put(mesh, Greenery.tree(int(big * 100.0), tint), base + Vector3(0, 0, -0.15),
				_any_way(big), 0.95 + big * 0.5)
		elif big < 0.80 and _level(grid, column, 1):
			_put(mesh, _bench(), base + Vector3(0, 0, 0.05))
		else:
			_put(mesh, _park_lamp(), base)
			glow.ellipsoid(base + Vector3(0, 1.98, 0), Vector3(0.24, 0.28, 0.24), LANTERN, 12)
			_shine(halo, base + Vector3(0, 1.98, 0.2), LANTERN, 0.95)
		return
	var roll := _roll(column, 2)
	if roll < 0.14:
		_put(mesh, _rocks(), base + Vector3(0, 0, 0.2), _any_way(roll))
	elif roll < 0.24:
		_put(mesh, _mushrooms(), base + Vector3(0, 0, 0.3), _any_way(roll))
	elif roll < 0.36:
		_put(mesh, Greenery.bush(column, Greenery.LEAF_DARK), base + Vector3(0, 0, 0.0), 0.0, 0.8)


static func _street(
	mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, grid: Grid, base: Vector3, column: int
) -> void:
	var big := _deal(column, 6, 3)
	if big >= 0.0:
		if big < 0.45:
			_put(mesh, _street_lamp(), base + Vector3(0, 0, -0.1))
			glow.ellipsoid(base + Vector3(0.50, 2.44, -0.1), Vector3(0.24, 0.09, 0.17), LANTERN, 12)
			_shine(halo, base + Vector3(0.50, 2.40, 0.05), LANTERN, 0.9)
		elif big < 0.72 and _level(grid, column, 1):
			_put(mesh, _planter(), base + Vector3(0, 0, 0.05))
		else:
			_put(mesh, _postbox(), base + Vector3(0, 0, 0.05), -0.25)
		return
	# One small thing to a stretch as well: a pavement is tidier than a park.
	var roll := _deal(column, 4, 33)
	if roll < 0.0:
		return
	if roll < 0.30:
		_put(mesh, _hydrant(), base + Vector3(0, 0, 0.2))
	elif roll < 0.48:
		_put(mesh, _cone(), base + Vector3(0, 0, 0.2))
	elif roll < 0.75:
		mesh.cylinder(base + Vector3(0, 0.002, 0.2), 0.24, 0.006, Color("6f757d"), Vector3.ZERO, 18)
		mesh.torus(base + Vector3(0, 0.002, 0.2), 0.19, 0.215, Color("5b6169"), Vector3.ZERO,
			Vector3(1, 0.2, 1), 16)


static func _pier(
	mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, grid: Grid, base: Vector3,
	column: int, on_seam: bool
) -> void:
	if on_seam:
		_put(mesh, _railing(), base + Vector3(0, 0, -0.27))
		if column % 5 == 0:
			glow.ellipsoid(base + Vector3(-0.46, 1.15, -0.27), Vector3(0.15, 0.18, 0.15), LANTERN, 10)
			_shine(halo, base + Vector3(-0.46, 1.15, -0.1), LANTERN, 0.6)
	var big := _deal(column, 8, 4)
	if big >= 0.0 and _level(grid, column, 1):
		if big < 0.50:
			_put(mesh, _parasol(int(big * 30.0)), base + Vector3(0, 0, 0.12))
		elif big < 0.75:
			_put(mesh, _crates(), base + Vector3(0, 0, 0.10), 0.15)
		else:
			_put(mesh, _telescope(), base + Vector3(0, 0, 0.1), -0.5)
		return
	var roll := _roll(column, 4)
	if roll < 0.07 and on_seam:
		_put(mesh, _lifebuoy(), base + Vector3(0.05, 0.56, -0.16))
	elif roll < 0.13:
		_put(mesh, _bollard(), base + Vector3(0, 0, 0.2))


static func _market(
	mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, grid: Grid, base: Vector3, column: int
) -> void:
	var line := Art.world_point(Vector2(0, ChunkLibrary.SEAM_ROW * Grid.TILE)).y + 3.05
	if posmod(column, 6) == 0:
		var tall := maxf(line - base.y, 0.6)
		mesh.cylinder(base + Vector3(0, tall * 0.5, -0.28), 0.045, tall, Greenery.BARK.darkened(0.2),
			Vector3.ZERO, 8)
		mesh.ellipsoid(base + Vector3(0, tall, -0.28), Vector3.ONE * 0.13, Art.MUSTARD, 8)
	# String lights sag from post to post, every column drawing its own length.
	for bulb in 2:
		var along := fposmod(column + bulb * 0.5, 6.0) / 6.0
		var next := along + 0.5 / 6.0
		var at := Vector3(base.x + bulb * 0.5, line - sin(along * PI) * 0.42, base.z - 0.28)
		var after := Vector3(at.x + 0.5, line - sin(next * PI) * 0.42, at.z)
		mesh.beam(at, after, 0.016, Art.INK)
		var tint := posmod(column * 2 + bulb, 3)
		_put(glow, _bulb(tint), at - Vector3(0, 0.075, 0))
		_put(halo, _bulb_shine(tint), at + Vector3(0, -0.075, 0.1))
	# Paper lanterns hang from the line, well above the lane: one on the ground
	# behind her would set her alight.
	if posmod(column, 6) == 3 and _roll(column, 55) < 0.75:
		_lantern(mesh, glow, halo, Vector3(base.x, line - 0.42 - 0.62, base.z - 0.28))
	var big := _deal(column, 9, 5)
	if big >= 0.0 and _level(grid, column, 2):
		if big < 0.42:
			var truck := int(big * 40.0) % 3
			_put(mesh, _food_truck(truck), base + Vector3(0, 0, -0.62), 0.0, 0.94)
			_truck_lights(glow, halo, base + Vector3(0, 0, -0.62), 0.94)
		else:
			_put(mesh, _stall(int(big * 30.0) % 3), base + Vector3(0, 0, -0.05))
			glow.ellipsoid(base + Vector3(0, 1.30, 0.22), Vector3(0.18, 0.22, 0.18), LANTERN, 10)
			_shine(halo, base + Vector3(0, 1.30, 0.35), LANTERN, 0.9)
			halo.halo(base + Vector3(0, 0.012, 0.75), 1.1, LANTERN, 0.22, true)
		return
	if _roll(column, 56) < 0.09:
		_put(mesh, _barrel(), base + Vector3(0, 0, 0.12))


## A lamp's bloom and the pool under it.
static func _shine(halo: MeshBuilder, at: Vector3, tint: Color, radius: float) -> void:
	halo.halo(at, radius, tint, 0.42)


# --------------------------------------------------------------------------
# Beyond the playfield, on the far ground
# --------------------------------------------------------------------------


## Detail for the empty land behind the run: it is always in shot, because the
## camera looks a little down on it.
static func _beyond(
	mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, biome: int, column: int, seam: Vector3
) -> void:
	var roll := _roll(column, 21)
	var depth := -2.4 - 4.2 * _roll(column, 22)
	match biome:
		ChunkLibrary.Biome.BACKYARD:
			if roll < 0.30:
				_put(mesh, _tuft(), seam + Vector3(0, 0, depth), _any_way(roll))
			elif roll < 0.42:
				_put(mesh, Greenery.bush(column, Greenery.LEAF_LIGHT), seam + Vector3(0, 0, depth),
					0.0, 0.75)
		ChunkLibrary.Biome.PARK:
			# A gravel path wanders along behind the run.
			var from := -3.3 + 0.75 * sin(column * 0.33)
			var to := -3.3 + 0.75 * sin((column + 1) * 0.33)
			var path := Color("dcc795")
			mesh.shaded_quad(seam + Vector3(-0.5, 0.012, from + 0.65), seam + Vector3(0.5, 0.012, to + 0.65),
				seam + Vector3(0.5, 0.012, to - 0.65), seam + Vector3(-0.5, 0.012, from - 0.65),
				path, path.darkened(0.06))
			if roll < 0.26:
				_put(mesh, _tuft(), seam + Vector3(0, 0, -5.2 - roll * 4.0), _any_way(roll))
			elif roll < 0.36:
				_put(mesh, Greenery.bush(column), seam + Vector3(0, 0, -5.6), 0.0, 0.9)
		ChunkLibrary.Biome.STREET:
			# Two lanes, a dashed line and the pavement across the road.
			if posmod(column, 3) != 2:
				mesh.box(seam + Vector3(0, 0.008, -3.7), Vector3(1.0 if posmod(column, 3) == 0 else 0.6,
					0.010, 0.13), Color("f4ecd8"))
			mesh.box(seam + Vector3(0, 0.05, -6.55), Vector3(0.985, 0.13, 0.22), Color("cfc8bb"))
			mesh.box(seam + Vector3(0, 0.04, -8.2), Vector3(0.985, 0.10, 3.1),
				Color("bdb5a8").darkened(0.04 * (column % 2)))
			var car := _deal(column, 11, 23)
			if car >= 0.0:
				_put(mesh, _car(int(car * 40.0) % 4), seam + Vector3(0, 0, -2.65))
		ChunkLibrary.Biome.PIER:
			for glint in 2:
				var at := seam + Vector3(-0.3 + 0.6 * _roll(column, 24 + glint), 0.01,
					-2.2 - 9.5 * _roll(column, 26 + glint))
				mesh.ellipsoid(at, Vector3(0.75 + 0.4 * roll, 0.012, 0.055), Color("d7eef2"), 8)
			if roll > 0.955:
				_put(mesh, _buoy(), seam + Vector3(0, 0, depth - 1.0))
		ChunkLibrary.Biome.MARKET:
			var table := _deal(column, 7, 25)
			if table >= 0.0:
				_put(mesh, _cafe_table(), seam + Vector3(0, 0, -3.6 - table * 1.4))
				glow.ellipsoid(seam + Vector3(0, 0.62, -3.6 - table * 1.4), Vector3(0.08, 0.11, 0.08),
					LANTERN, 8)
				halo.halo(seam + Vector3(0, 0.62, -3.3 - table * 1.4), 0.55, LANTERN, 0.36)


# --------------------------------------------------------------------------
# Set pieces
# --------------------------------------------------------------------------


const GATE_NAMES := {
	ChunkLibrary.Biome.BACKYARD: "THE BACKYARD", ChunkLibrary.Biome.PARK: "THE PARK",
	ChunkLibrary.Biome.STREET: "MAIN STREET", ChunkLibrary.Biome.PIER: "BOARDWALK PIER",
	ChunkLibrary.Biome.MARKET: "NIGHT MARKET",
}


## The "Welcome to" set piece: an arch with the biome's name on it.
static func _gate(
	mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, at: Vector3, biome: int
) -> void:
	_put(mesh, _gate_prefab(biome), at)
	if biome == ChunkLibrary.Biome.MARKET or biome == ChunkLibrary.Biome.PIER:
		for bulb in 13:
			var along := bulb / 12.0 * 2.0 - 1.0
			var spot := at + Vector3(along * 1.62, 2.86 + 0.34 * (1.0 - along * along), 0.10)
			_put(glow, _bulb(bulb % 2), spot, 0.0, 0.8)
			_put(halo, _bulb_shine(0), spot + Vector3(0, 0, 0.05), 0.0, 0.8)


static func _gate_prefab(biome: int) -> MeshBuilder:
	var key := "gate_%d" % biome
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := MeshBuilder.new()
	var colours := palette(biome)
	var post: Color = (colours["plank"] as Color).darkened(0.08)
	var board: Color = {
		ChunkLibrary.Biome.BACKYARD: Color("d8608a"), ChunkLibrary.Biome.PARK: Color("4a9160"),
		ChunkLibrary.Biome.STREET: Color("3a92a2"), ChunkLibrary.Biome.PIER: Color("4680bd"),
		ChunkLibrary.Biome.MARKET: Color("a84274"),
	}.get(biome, Color("d8608a"))
	for side: float in [-1.0, 1.0]:
		mesh.rounded_box(Vector3(1.62 * side, 1.28, 0), Vector3(0.20, 2.56, 0.20), 0.04, post)
		mesh.rounded_box(Vector3(1.62 * side, 0.12, 0), Vector3(0.32, 0.24, 0.32), 0.05, post.darkened(0.2))
		mesh.ellipsoid(Vector3(1.62 * side, 2.68, 0), Vector3.ONE * 0.27, Art.MUSTARD, 14)
	# The board is an arch: straight below, bowed on top.
	var outline := PackedVector2Array([Vector2(-1.74, 2.10), Vector2(1.74, 2.10)])
	var inset := PackedVector2Array([Vector2(-1.63, 2.19), Vector2(1.63, 2.19)])
	for step in 13:
		var along := 1.0 - step / 6.0
		outline.append(Vector2(along * 1.74, 2.76 + 0.34 * (1.0 - along * along)))
		inset.append(Vector2(along * 1.63, 2.68 + 0.32 * (1.0 - along * along)))
	mesh.extrude(outline, 0.14, Art.CREAM)
	mesh.extrude(inset, 0.18, board)
	mesh.text(Vector3(0, 2.75, 0.10), "WELCOME TO", 0.115, Art.CREAM, 2.4)
	mesh.text(Vector3(0, 2.44, 0.10), GATE_NAMES.get(biome, ""), 0.25, Art.CREAM, 2.95)
	if biome == ChunkLibrary.Biome.BACKYARD or biome == ChunkLibrary.Biome.PARK:
		for side: float in [-1.0, 1.0]:
			mesh.stamp(Greenery.bush(0, Greenery.LEAF, Art.PETAL),
				Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3(1.75 * side, 0, 0.12)))
	_prefabs[key] = mesh
	return mesh


## The finish set piece on its own, `{lit, glow, halo}`, for the gallery.
static func goal_mesh(biome: int) -> Dictionary:
	var lit := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var halo := MeshBuilder.new()
	_goal(lit, glow, halo, Vector3.ZERO, biome, true)
	return {"lit": lit.finish(), "glow": glow.finish(), "halo": halo.finish()}


## A stage's finish: a food truck with its hatch lit and a chequered banner
## over the line, so the end of the course reads from a screen away.
static func _goal(
	mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, at: Vector3, biome: int, whole := false
) -> void:
	var truck := at + Vector3(2.05, 0, -0.42)
	if whole:
		# The gallery's turntable shows the back of it too.
		mesh.stamp(_food_truck(biome % 3), Transform3D(Basis.from_scale(Vector3.ONE * 1.12), truck))
	else:
		_put(mesh, _food_truck(biome % 3), truck, 0.0, 1.12)
	_truck_lights(glow, halo, truck, 1.12)
	# A chequered flag on a pole at the line, facing the side camera.
	mesh.cylinder(at + Vector3(0.0, 1.55, 0.3), 0.045, 3.1, WHITE, Vector3.ZERO, 12)
	mesh.ellipsoid(at + Vector3(0.0, 3.15, 0.3), Vector3.ONE * 0.17, Art.MUSTARD, 14)
	mesh.rounded_box(at + Vector3(0, 0.07, 0.3), Vector3(0.34, 0.14, 0.34), 0.04, STEEL)
	for column in 6:
		for row in 4:
			var colour := Art.INK if (column + row) % 2 == 0 else WHITE
			# The cloth ripples, so it never looks like a tiled wall.
			var wave := sin(column * 1.1) * 0.035
			mesh.box(at + Vector3(0.135 + column * 0.18, 2.96 - row * 0.18 - column * 0.012, 0.3 + wave),
				Vector3(0.186, 0.182, 0.022), colour, Vector3(0, -cos(column * 1.1) * 0.21, 0))


# --------------------------------------------------------------------------
# Prefabs
# --------------------------------------------------------------------------


static func _start(key: String) -> MeshBuilder:
	var mesh := MeshBuilder.new()
	_prefabs[key] = mesh
	return mesh


const BULBS: Array[Color] = [LANTERN, LANTERN_RED, Color("7fe0d0")]


static func _bulb(tint: int) -> MeshBuilder:
	var key := "bulb_%d" % tint
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := _start(key)
	mesh.ellipsoid(Vector3.ZERO, Vector3(0.10, 0.13, 0.10), BULBS[tint], 7)
	return mesh


static func _bulb_shine(tint: int) -> MeshBuilder:
	var key := "bulb_shine_%d" % tint
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := _start(key)
	mesh.halo(Vector3.ZERO, 0.30, BULBS[tint], 0.34, false, 9)
	return mesh


static func _picket_fence() -> MeshBuilder:
	if _prefabs.has("picket"):
		return _prefabs["picket"]
	var mesh := _start("picket")
	for rail: float in [0.20, 0.50]:
		mesh.box(Vector3(0, rail, -0.03), Vector3(1.0, 0.075, 0.035), WHITE.darkened(0.10))
	for picket in 4:
		var x := -0.375 + picket * 0.25
		var tall := 0.70 + 0.05 * (picket % 2)
		mesh.extrude(PackedVector2Array([
			Vector2(x - 0.07, 0.03), Vector2(x + 0.07, 0.03), Vector2(x + 0.07, tall - 0.07),
			Vector2(x, tall), Vector2(x - 0.07, tall - 0.07),
		]), 0.035, WHITE)
	return mesh


static func _tuft() -> MeshBuilder:
	if _prefabs.has("tuft"):
		return _prefabs["tuft"]
	var mesh := _start("tuft")
	for blade in 7:
		var spin := blade * 2.4
		mesh.cylinder(Vector3(0.10 * sin(spin), 0.10, 0.06 * cos(spin)), 0.026, 0.24,
			Greenery.LEAF if blade % 2 == 0 else Greenery.LEAF_LIGHT,
			Vector3(0.2 * cos(spin), 0, -0.45 * sin(spin)), 4, 0.05)
	return mesh


## Her own front door, name over it.
static func _kennel() -> MeshBuilder:
	if _prefabs.has("kennel"):
		return _prefabs["kennel"]
	var mesh := _start("kennel")
	var wall := Color("eab877")
	var roof := Art.PINK
	mesh.extrude(PackedVector2Array([
		Vector2(-0.44, 0.04), Vector2(0.44, 0.04), Vector2(0.44, 0.52), Vector2(0, 0.92),
		Vector2(-0.44, 0.52),
	]), 0.78, wall)
	for groove in 4:
		mesh.box(Vector3(0, 0.14 + groove * 0.13, 0.392), Vector3(0.87, 0.010, 0.006), wall.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		mesh.rounded_box(Vector3(0.26 * side, 0.735, 0), Vector3(0.70, 0.07, 0.98), 0.025, roof,
			Vector3(0, 0, -0.74 * side))
	mesh.rounded_box(Vector3(0, 0.945, 0), Vector3(0.10, 0.07, 1.0), 0.03, Art.BLOSSOM)
	var door := PackedVector2Array([Vector2(-0.18, 0.04), Vector2(0.18, 0.04)])
	for step in 9:
		var angle := PI * step / 8.0
		door.append(Vector2(cos(angle) * 0.18, 0.33 + sin(angle) * 0.18))
	mesh.extrude(door, 0.80, Color("43291f"))
	mesh.rounded_box(Vector3(0, 0.655, 0.41), Vector3(0.44, 0.125, 0.03), 0.012, Art.CREAM)
	mesh.text(Vector3(0, 0.655, 0.43), "DOLCE", 0.085, Color("5b3420"), 0.40)
	mesh.lathe(Vector3(0.62, 0, 0.30), PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.12, 0.09), Vector2(0.10, 0.09),
		Vector2(0.09, 0.05), Vector2(0.0, 0.05),
	]), PackedColorArray([roof, roof, roof, roof, Color("8fd0e6"), Color("8fd0e6")]), 18)
	return mesh


static func _ball() -> MeshBuilder:
	if _prefabs.has("ball"):
		return _prefabs["ball"]
	var mesh := _start("ball")
	# Hers, like the kennel, so it is her pink.
	mesh.ellipsoid(Vector3(0, 0.12, 0), Vector3.ONE * 0.24, Art.PINK, 24)
	mesh.repaint(0, func(point: Vector3, color: Color) -> Color:
		return Art.CREAM if absf(point.x + (point.y - 0.12) * 0.4) < 0.034 else color)
	return mesh


static func _bench() -> MeshBuilder:
	if _prefabs.has("bench"):
		return _prefabs["bench"]
	var mesh := _start("bench")
	var wood := Color("b57b48")
	for slat in 3:
		mesh.rounded_box(Vector3(0, 0.36, -0.02 + slat * 0.12), Vector3(1.35, 0.045, 0.10), 0.015, wood)
	for slat in 2:
		mesh.rounded_box(Vector3(0, 0.52 + slat * 0.15, -0.13 - slat * 0.03),
			Vector3(1.35, 0.11, 0.045), 0.015, wood.lightened(0.05), Vector3(-0.15, 0, 0))
	for side: float in [-1.0, 1.0]:
		mesh.tube(PackedVector3Array([Vector3(0.56 * side, 0.0, 0.24), Vector3(0.56 * side, 0.30, 0.22)]),
			PackedVector2Array([Vector2(0.028, 0.028)]), PackedColorArray([IRON]), 8, 1)
		mesh.beam(Vector3(0.56 * side, 0.0, -0.16), Vector3(0.56 * side, 0.74, -0.20), 0.05, IRON)
		mesh.beam(Vector3(0.56 * side, 0.32, -0.16), Vector3(0.56 * side, 0.32, 0.26), 0.05, IRON)
		mesh.beam(Vector3(0.56 * side, 0.52, -0.14), Vector3(0.56 * side, 0.52, 0.20), 0.045, IRON)
	return mesh


static func _park_lamp() -> MeshBuilder:
	if _prefabs.has("park_lamp"):
		return _prefabs["park_lamp"]
	var mesh := _start("park_lamp")
	var iron := Color("35564a")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.15, 0.06), Vector2(0.075, 0.14),
		Vector2(0.055, 0.30), Vector2(0.038, 0.40), Vector2(0.034, 1.66), Vector2(0.07, 1.72),
		Vector2(0.10, 1.82), Vector2(0.0, 1.83),
	]), PackedColorArray([iron]), 14)
	mesh.lathe(Vector3(0, 2.10, 0), PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.16, 0.03), Vector2(0.05, 0.12),
		Vector2(0.025, 0.20), Vector2(0.0, 0.22),
	]), PackedColorArray([iron]), 14)
	return mesh


static func _rocks() -> MeshBuilder:
	if _prefabs.has("rocks"):
		return _prefabs["rocks"]
	var mesh := _start("rocks")
	mesh.sculpt(Vector3(0, 0.08, 0), [
		[Vector3(0, 0.08, 0), Vector3(0.24, 0.17, 0.18)],
		[Vector3(0.24, 0.05, 0.0), Vector3(0.14, 0.10, 0.12)],
	], 0.03, func(point: Vector3) -> Color:
		return STONE.darkened(0.25).lerp(STONE.lightened(0.12), smoothstep(0.0, 0.22, point.y)), 12, 8)
	mesh.ellipsoid(Vector3(-0.10, 0.215, 0.03), Vector3(0.22, 0.05, 0.16), Color("7fb554"), 8)
	return mesh


static func _mushrooms() -> MeshBuilder:
	if _prefabs.has("mushrooms"):
		return _prefabs["mushrooms"]
	var mesh := _start("mushrooms")
	for cap: Vector3 in [Vector3(-0.10, 0.20, 0), Vector3(0.09, 0.13, 0.05)]:
		mesh.cylinder(Vector3(cap.x, cap.y * 0.5, cap.z), cap.y * 0.17, cap.y, Art.CREAM, Vector3.ZERO, 8)
		mesh.lathe(cap, PackedVector2Array([
			Vector2(0.0, -0.02), Vector2(cap.y * 0.62, -0.02), Vector2(cap.y * 0.58, cap.y * 0.22),
			Vector2(cap.y * 0.32, cap.y * 0.46), Vector2(0.0, cap.y * 0.54),
		]), PackedColorArray([Art.CREAM, Art.KETCHUP, Art.KETCHUP, Art.KETCHUP, Art.KETCHUP]), 12)
		for spot: Vector2 in [Vector2(-0.25, 0.30), Vector2(0.18, 0.38), Vector2(0.02, 0.16)]:
			mesh.ellipsoid(cap + Vector3(spot.x, spot.y, 0.42 - spot.y * 0.5) * cap.y,
				Vector3.ONE * cap.y * 0.17, Art.CREAM, 6)
	return mesh


static func _street_lamp() -> MeshBuilder:
	if _prefabs.has("street_lamp"):
		return _prefabs["street_lamp"]
	var mesh := _start("street_lamp")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.12, 0.20), Vector2(0.055, 0.26),
		Vector2(0.042, 2.30), Vector2(0.0, 2.32),
	]), PackedColorArray([IRON]), 12)
	mesh.tube(PackedVector3Array([Vector3(0, 2.22, 0), Vector3(0.10, 2.48, 0), Vector3(0.40, 2.53, 0)]),
		PackedVector2Array([Vector2(0.034, 0.034)]), PackedColorArray([IRON]), 8)
	mesh.rounded_box(Vector3(0.50, 2.51, 0), Vector3(0.36, 0.10, 0.24), 0.04, IRON)
	# A banner for whichever fair is in town.
	mesh.box(Vector3(-0.21, 1.78, 0), Vector3(0.28, 0.52, 0.02), Color("ee9a86"))
	mesh.box(Vector3(-0.21, 1.78, 0.012), Vector3(0.20, 0.10, 0.01), Art.CREAM)
	mesh.beam(Vector3(0, 2.05, 0), Vector3(-0.37, 2.05, 0), 0.03, IRON)
	return mesh


static func _planter() -> MeshBuilder:
	if _prefabs.has("planter"):
		return _prefabs["planter"]
	var mesh := _start("planter")
	mesh.rounded_box(Vector3(0, 0.20, 0), Vector3(1.10, 0.40, 0.42), 0.04, Color("8d6a55"))
	mesh.rounded_box(Vector3(0, 0.40, 0), Vector3(1.18, 0.07, 0.50), 0.03, Color("a88068"))
	for shrub in 3:
		mesh.stamp(Greenery.bush(shrub, Greenery.LEAF, Color("f5c24c") if shrub == 1 else Color.TRANSPARENT),
			Transform3D(Basis.from_scale(Vector3.ONE * 0.62), Vector3(-0.36 + shrub * 0.36, 0.40, 0)))
	return mesh


static func _postbox() -> MeshBuilder:
	if _prefabs.has("postbox"):
		return _prefabs["postbox"]
	var mesh := _start("postbox")
	var blue := Color("5d8fc9")
	mesh.rounded_box(Vector3(0, 0.46, 0), Vector3(0.46, 0.66, 0.40), 0.05, blue)
	mesh.cylinder(Vector3(0, 0.76, 0), 0.23, 0.40, blue, Vector3(PI / 2, 0, 0), 18)
	mesh.box(Vector3(0, 0.80, 0.204), Vector3(0.28, 0.045, 0.02), Art.INK)
	mesh.box(Vector3(0, 0.55, 0.204), Vector3(0.24, 0.16, 0.01), Art.CREAM)
	for foot: float in [-0.17, 0.17]:
		mesh.box(Vector3(foot, 0.07, 0), Vector3(0.06, 0.14, 0.34), blue.darkened(0.3))
	return mesh


static func _hydrant() -> MeshBuilder:
	if _prefabs.has("hydrant"):
		return _prefabs["hydrant"]
	var mesh := _start("hydrant")
	var red := Color("e2695a")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.155, 0.0), Vector2(0.155, 0.05), Vector2(0.105, 0.06),
		Vector2(0.100, 0.34), Vector2(0.128, 0.35), Vector2(0.128, 0.385), Vector2(0.105, 0.44),
		Vector2(0.055, 0.49), Vector2(0.030, 0.50), Vector2(0.030, 0.54), Vector2(0.0, 0.545),
	]), PackedColorArray([red.darkened(0.2), red.darkened(0.2), red, red, red, red.lightened(0.1),
		red.lightened(0.1), red, red, WHITE, WHITE, WHITE]), 16)
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(Vector3(0.12 * side, 0.27, 0), 0.045, 0.09, WHITE, Vector3(0, 0, PI / 2), 10)
	mesh.cylinder(Vector3(0, 0.25, 0.11), 0.060, 0.08, WHITE, Vector3(PI / 2, 0, 0), 12)
	return mesh


static func _cone() -> MeshBuilder:
	if _prefabs.has("cone"):
		return _prefabs["cone"]
	var mesh := _start("cone")
	var orange := Color("f08a3c")
	mesh.rounded_box(Vector3(0, 0.025, 0), Vector3(0.32, 0.05, 0.32), 0.02, orange.darkened(0.15))
	mesh.lathe(Vector3(0, 0.04, 0), PackedVector2Array([
		Vector2(0.115, 0.0), Vector2(0.085, 0.13), Vector2(0.085, 0.13), Vector2(0.062, 0.23),
		Vector2(0.062, 0.23), Vector2(0.026, 0.38), Vector2(0.0, 0.385),
	]), PackedColorArray([orange, orange, WHITE, WHITE, orange, orange, orange]), 16)
	return mesh


## A toy-like parked car, low and round.
static func _car(paint: int) -> MeshBuilder:
	var key := "car_%d" % paint
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := _start(key)
	var body: Color = [Color("ee8577"), Color("6fb2da"), Color("f5cd78"), Color("9fceaa")][paint]
	mesh.sculpt(Vector3(0, 0.42, 0), [
		[Vector3(0, 0.36, 0), Vector3(1.02, 0.25, 0.44)],
		[Vector3(0.52, 0.36, 0.20), Vector3(0.46, 0.22, 0.28)],
		[Vector3(-0.55, 0.38, 0.20), Vector3(0.44, 0.23, 0.28)],
	], 0.10, func(point: Vector3) -> Color:
		return body.darkened(0.25 * smoothstep(0.26, 0.12, point.y)), 24, 18)
	mesh.sculpt(Vector3(-0.08, 0.66, 0), [
		[Vector3(-0.08, 0.64, 0), Vector3(0.56, 0.30, 0.37)],
		[Vector3(-0.08, 0.60, 0.15), Vector3(0.52, 0.27, 0.22)],
	], 0.06, func(point: Vector3) -> Color:
		var pillar := absf(point.x + 0.08) < 0.035 or point.y > 0.845
		return body.lightened(0.04) if pillar else Color("cfe8f0"), 24, 14)
	for end: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			mesh.cylinder(Vector3(0.58 * end, 0.19, 0.38 * side), 0.19, 0.15, Art.INK,
				Vector3(PI / 2, 0, 0), 18)
			mesh.cylinder(Vector3(0.58 * end, 0.19, 0.46 * side), 0.095, 0.02, Color("d8dde2"),
				Vector3(PI / 2, 0, 0), 12)
			mesh.ellipsoid(Vector3(0.94 * end, 0.42, 0.26 * side), Vector3(0.10, 0.12, 0.15),
				Color("fff2c4") if end > 0.0 else Color("d8432f"), 10)
		mesh.rounded_box(Vector3(0.98 * end, 0.24, 0), Vector3(0.11, 0.09, 0.80), 0.03, Color("d8dde2"))
	return mesh


static func _railing() -> MeshBuilder:
	if _prefabs.has("railing"):
		return _prefabs["railing"]
	var mesh := _start("railing")
	var white := Color("f3ead8")
	mesh.rounded_box(Vector3(-0.46, 0.50, 0), Vector3(0.12, 1.0, 0.12), 0.025, white)
	mesh.rounded_box(Vector3(-0.46, 1.02, 0), Vector3(0.17, 0.06, 0.17), 0.02, Color("4f93b8"))
	mesh.box(Vector3(0, 0.86, 0), Vector3(1.0, 0.075, 0.075), white)
	mesh.box(Vector3(0, 0.24, 0), Vector3(1.0, 0.05, 0.05), white.darkened(0.06))
	for baluster in 3:
		mesh.box(Vector3(-0.23 + baluster * 0.24, 0.55, 0), Vector3(0.045, 0.58, 0.045), white.darkened(0.04))
	return mesh


static func _parasol(variant: int) -> MeshBuilder:
	var key := "parasol_%d" % (variant % 3)
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := _start(key)
	var cloth: Color = [Color("ee8088"), Color("72b4dc"), Color("f6c964")][variant % 3]
	mesh.cylinder(Vector3(0, 0.88, 0), 0.026, 1.76, WHITE, Vector3.ZERO, 8)
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.36), Vector2(0.29, 0.36), Vector2(0.30, 0.385), Vector2(0.28, 0.41),
		Vector2(0.0, 0.415),
	]), PackedColorArray([Color("d8b586"), Color("d8b586"), WHITE, WHITE, WHITE]), 18)
	mesh.cylinder(Vector3(0, 0.03, 0), 0.20, 0.06, STEEL, Vector3.ZERO, 14)
	# Eight panels, alternately striped, with a scalloped hem.
	const PANELS := 8
	for panel in PANELS:
		var a := TAU * panel / PANELS
		var b := TAU * (panel + 1) / PANELS
		var tone := cloth if panel % 2 == 0 else Color("fbf3e2")
		var tip := Vector3(0, 1.86, 0)
		var first := Vector3(cos(a) * 0.74, 1.50, sin(a) * 0.74)
		var second := Vector3(cos(b) * 0.74, 1.50, sin(b) * 0.74)
		var shoulder_a := Vector3(cos(a) * 0.42, 1.74, sin(a) * 0.42)
		var shoulder_b := Vector3(cos(b) * 0.42, 1.74, sin(b) * 0.42)
		mesh.triangle(tip, shoulder_b, shoulder_a, tone)
		mesh.quad(shoulder_a, shoulder_b, second, first, tone)
		mesh.quad(first, second, shoulder_b, shoulder_a, tone.darkened(0.35))
		mesh.ellipsoid((first + second) * 0.5 + Vector3(0, -0.02, 0), Vector3(0.54, 0.13, 0.02),
			tone.darkened(0.08), 8, Vector3(0, -(a + b) * 0.5 + PI / 2, 0))
	mesh.ellipsoid(Vector3(0, 1.90, 0), Vector3.ONE * 0.09, WHITE, 8)
	return mesh


static func _crates() -> MeshBuilder:
	if _prefabs.has("crates"):
		return _prefabs["crates"]
	var mesh := _start("crates")
	var wood := Color("b98a58")
	for crate: Array in [[Vector3(-0.24, 0.22, 0), 0.44, 0.0], [Vector3(0.26, 0.19, 0.04), 0.38, 0.25],
			[Vector3(-0.18, 0.60, 0), 0.32, -0.3]]:
		var at: Vector3 = crate[0]
		var size: float = crate[1]
		var turn := Vector3(0, crate[2], 0)
		var basis := Basis.from_euler(turn)
		mesh.box(at, Vector3.ONE * size * 0.94, wood.darkened(0.18), turn)
		for bar: float in [-1.0, 1.0]:
			mesh.box(at + basis * Vector3(0, size * 0.42 * bar, size * 0.48),
				Vector3(size, size * 0.15, size * 0.06), wood, turn)
			mesh.box(at + basis * Vector3(size * 0.42 * bar, 0, size * 0.48),
				Vector3(size * 0.15, size, size * 0.065), wood.lightened(0.05), turn)
	mesh.torus(Vector3(0.27, 0.42, 0.04), 0.075, 0.145, Color("e9dcc0"))
	return mesh


static func _telescope() -> MeshBuilder:
	if _prefabs.has("telescope"):
		return _prefabs["telescope"]
	var mesh := _start("telescope")
	var teal := Color("3f8f9c")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.15, 0.05), Vector2(0.05, 0.10),
		Vector2(0.042, 0.92), Vector2(0.0, 0.93),
	]), PackedColorArray([IRON]), 12)
	mesh.rounded_box(Vector3(0, 1.05, 0), Vector3(0.30, 0.25, 0.27), 0.07, teal)
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(Vector3(0.22, 1.09, 0.07 * side), 0.060, 0.18, teal.darkened(0.1),
			Vector3(0, 0, -PI / 2), 12)
		mesh.cylinder(Vector3(0.315, 1.09, 0.07 * side), 0.048, 0.01, GLASS, Vector3(0, 0, -PI / 2), 12)
	return mesh


static func _lifebuoy() -> MeshBuilder:
	if _prefabs.has("lifebuoy"):
		return _prefabs["lifebuoy"]
	var mesh := _start("lifebuoy")
	mesh.torus(Vector3.ZERO, 0.115, 0.225, Color("ee7a70"), Vector3(PI / 2, 0, 0))
	mesh.repaint(0, func(point: Vector3, color: Color) -> Color:
		return WHITE if absf(sin(atan2(point.y, point.x) * 2.0)) < 0.42 else color)
	return mesh


static func _bollard() -> MeshBuilder:
	if _prefabs.has("bollard"):
		return _prefabs["bollard"]
	var mesh := _start("bollard")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.15, 0.0), Vector2(0.13, 0.04), Vector2(0.085, 0.10),
		Vector2(0.080, 0.24), Vector2(0.135, 0.29), Vector2(0.125, 0.35), Vector2(0.0, 0.37),
	]), PackedColorArray([IRON]), 14)
	for turn in 2:
		mesh.torus(Vector3(0, 0.13 + turn * 0.045, 0), 0.075, 0.125, Color("e9dcc0"), Vector3.ZERO,
			Vector3.ONE, 14)
	return mesh


static func _buoy() -> MeshBuilder:
	if _prefabs.has("buoy"):
		return _prefabs["buoy"]
	var mesh := _start("buoy")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, -0.06), Vector2(0.27, -0.04), Vector2(0.31, 0.07), Vector2(0.24, 0.17),
		Vector2(0.0, 0.18),
	]), PackedColorArray([Color("e0a52e")]), 14)
	for leg in 3:
		var angle := TAU * leg / 3.0
		mesh.beam(Vector3(cos(angle) * 0.17, 0.15, sin(angle) * 0.17), Vector3(cos(angle) * 0.05, 0.60,
			sin(angle) * 0.05), 0.030, Color("e0a52e"))
	mesh.cylinder(Vector3(0, 0.60, 0), 0.085, 0.03, IRON, Vector3.ZERO, 10)
	mesh.ellipsoid(Vector3(0, 0.67, 0), Vector3.ONE * 0.13, Color("ee7a70"), 10)
	return mesh


## A food truck with its hatch up. The run's finish and the Market's dressing
## are the same van in different paint.
static func _food_truck(livery: int) -> MeshBuilder:
	var key := "truck_%d" % livery
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := _start(key)
	var body: Color = [Color("f3e6cc"), Color("8fc9c0"), Color("f2b8a0")][livery]
	var trim: Color = [Art.KETCHUP, Color("d9793f"), Color("8f4f7a")][livery]
	mesh.rounded_box(Vector3(-0.15, 1.02, 0), Vector3(2.30, 1.36, 1.10), 0.16, body)
	mesh.rounded_box(Vector3(1.12, 0.78, 0), Vector3(0.72, 0.88, 1.04), 0.20, body)
	mesh.box(Vector3(0.05, 0.50, 0.555), Vector3(2.60, 0.16, 0.014), trim)
	mesh.box(Vector3(-0.15, 1.60, 0.552), Vector3(2.02, 0.05, 0.014), trim)
	# Cab glass, lamp and bumper.
	mesh.rounded_box(Vector3(1.20, 0.96, 0.515), Vector3(0.38, 0.30, 0.03), 0.012, GLASS)
	mesh.ellipsoid(Vector3(1.465, 0.62, 0.34), Vector3(0.08, 0.16, 0.18), Color("fff2c4"), 10)
	mesh.rounded_box(Vector3(0.05, 0.30, 0), Vector3(2.86, 0.14, 1.14), 0.05, STEEL)
	# The hatch: dark inside, a steel counter, sauce bottles and a menu.
	mesh.box(Vector3(-0.32, 1.13, 0.552), Vector3(1.36, 0.60, 0.012), Color("3a2a2a"))
	mesh.rounded_box(Vector3(-0.32, 0.80, 0.66), Vector3(1.50, 0.055, 0.26), 0.02, Color("d8dde2"))
	for bottle in 3:
		mesh.cylinder(Vector3(-0.78 + bottle * 0.11, 0.90, 0.68), 0.032, 0.15,
			[Art.KETCHUP, Art.MUSTARD, Greenery.LEAF][bottle], Vector3.ZERO, 8, 0.7)
	mesh.box(Vector3(0.60, 1.12, 0.560), Vector3(0.27, 0.46, 0.015), Color("34423c"))
	for line in 4:
		mesh.box(Vector3(0.60, 1.26 - line * 0.09, 0.570), Vector3(0.18 - 0.03 * (line % 2), 0.020, 0.006),
			Art.CREAM)
	for stripe in 7:
		var color := trim if stripe % 2 == 0 else WHITE
		var x := -0.97 + stripe * 0.2167
		mesh.box(Vector3(x, 1.54, 0.79), Vector3(0.2167, 0.035, 0.50), color, Vector3(0.36, 0, 0))
		mesh.ellipsoid(Vector3(x, 1.445, 1.022), Vector3(0.2167, 0.15, 0.03), color, 10)
	for wheel: float in [-0.82, 0.98]:
		mesh.cylinder(Vector3(wheel, 0.24, 0.47), 0.24, 0.18, Art.INK, Vector3(PI / 2, 0, 0), 20)
		mesh.cylinder(Vector3(wheel, 0.24, 0.565), 0.125, 0.02, Color("d8dde2"), Vector3(PI / 2, 0, 0), 14)
	# A burger the size of a dog on the roof, naturally.
	var roof := Vector3(-0.45, 1.70, 0.05)
	mesh.cylinder(roof + Vector3(0, 0.07, 0), 0.31, 0.12, Color("dc9a48"), Vector3.ZERO, 20)
	mesh.cylinder(roof + Vector3(0, 0.16, 0), 0.33, 0.08, Art.PATTY, Vector3.ZERO, 20)
	mesh.cylinder(roof + Vector3(0, 0.215, 0), 0.35, 0.03, Art.MUSTARD, Vector3.ZERO, 8)
	mesh.cylinder(roof + Vector3(0, 0.245, 0), 0.36, 0.035, Color("7fc04e"), Vector3.ZERO, 14)
	mesh.lathe(roof + Vector3(0, 0.26, 0), PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.32, 0.0), Vector2(0.33, 0.06), Vector2(0.26, 0.17),
		Vector2(0.13, 0.23), Vector2(0.0, 0.245),
	]), PackedColorArray([Color("d18a3a")]), 20)
	return mesh


static func _truck_lights(glow: MeshBuilder, halo: MeshBuilder, at: Vector3, size: float) -> void:
	glow.box(at + Vector3(-0.32, 1.15, 0.562) * size, Vector3(1.24, 0.46, 0.012) * size, LANTERN)
	# Someone is in there, cooking.
	glow.ellipsoid(at + Vector3(-0.12, 1.06, 0.572) * size, Vector3(0.24, 0.36, 0.012) * size,
		Color("a8683f"), 14)
	glow.ellipsoid(at + Vector3(-0.12, 1.30, 0.576) * size, Vector3(0.20, 0.17, 0.012) * size,
		Color("fff3dc"), 12)
	halo.halo(at + Vector3(-0.32, 1.12, 0.75) * size, 1.25 * size, LANTERN, 0.30)
	halo.halo(at + Vector3(-0.32, 0.014, 1.25) * size, 1.35 * size, LANTERN, 0.26, true)


static func _stall(variant: int) -> MeshBuilder:
	var key := "stall_%d" % variant
	if _prefabs.has(key):
		return _prefabs[key]
	var mesh := _start(key)
	var cloth: Color = [Color("d0628a"), Color("4f9cb4"), Color("dc9660")][variant]
	var wood := Color("8a5a3f")
	mesh.rounded_box(Vector3(0, 0.30, 0), Vector3(1.50, 0.60, 0.50), 0.03, wood)
	mesh.rounded_box(Vector3(0, 0.62, 0.03), Vector3(1.62, 0.06, 0.62), 0.02, wood.lightened(0.18))
	for side: float in [-1.0, 1.0]:
		mesh.box(Vector3(0.72 * side, 0.82, -0.20), Vector3(0.06, 1.64, 0.06), wood.darkened(0.2))
	for stripe in 8:
		var color := cloth if stripe % 2 == 0 else Color("f6e6cc")
		var x := -0.7875 + stripe * 0.225
		mesh.box(Vector3(x, 1.60, 0.06), Vector3(0.225, 0.04, 0.78), color, Vector3(0.28, 0, 0))
		mesh.ellipsoid(Vector3(x, 1.475, 0.425), Vector3(0.225, 0.19, 0.03), color, 10)
	# Bowls heaped with whatever this one sells.
	for bowl in 4:
		var at := Vector3(-0.54 + bowl * 0.36, 0.65, 0.12)
		var fill: Color = [Color("e2523c"), Color("7fc04e"), Color("f0b93f"),
			Color("e9dcc0")][(bowl + variant) % 4]
		mesh.lathe(at, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.14, 0.09),
			Vector2(0.12, 0.09), Vector2(0.0, 0.08)]), PackedColorArray([Color("d8cdb8")]), 12)
		for scoop in 5:
			var angle := TAU * scoop / 5.0
			mesh.ellipsoid(at + Vector3(cos(angle) * 0.06, 0.10, sin(angle) * 0.06), Vector3.ONE * 0.10, fill, 6)
		mesh.ellipsoid(at + Vector3(0, 0.15, 0), Vector3.ONE * 0.11, fill.lightened(0.1), 6)
	return mesh


static func _lantern(mesh: MeshBuilder, glow: MeshBuilder, halo: MeshBuilder, at: Vector3) -> void:
	_put(mesh, _lantern_frame(), at)
	glow.ellipsoid(at + Vector3(0, 0.29, 0), Vector3(0.30, 0.36, 0.30), LANTERN_RED, 14)
	halo.halo(at + Vector3(0, 0.29, 0.18), 0.75, LANTERN_RED, 0.38)


static func _lantern_frame() -> MeshBuilder:
	if _prefabs.has("lantern"):
		return _prefabs["lantern"]
	var mesh := _start("lantern")
	mesh.cylinder(Vector3(0, 0.06, 0), 0.10, 0.12, Color("3c2a33"), Vector3.ZERO, 12, 0.8)
	mesh.cylinder(Vector3(0, 0.48, 0), 0.085, 0.05, Art.MUSTARD.darkened(0.15), Vector3.ZERO, 12)
	mesh.torus(Vector3(0, 0.55, 0), 0.035, 0.055, Art.MUSTARD.darkened(0.15),
		Vector3(PI / 2, 0, 0), Vector3.ONE, 12)
	for band: float in [-0.09, 0.0, 0.09]:
		var radius := 0.152 * sqrt(1.0 - pow(band / 0.185, 2.0))
		mesh.torus(Vector3(0, 0.29 + band, 0), radius - 0.004, radius + 0.004, Color("b8402f"),
			Vector3.ZERO, Vector3.ONE, 14)
	return mesh


static func _barrel() -> MeshBuilder:
	if _prefabs.has("barrel"):
		return _prefabs["barrel"]
	var mesh := _start("barrel")
	var wood := Color("9a6a48")
	var hoop := Color("565064")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.19, 0.0), Vector2(0.215, 0.10), Vector2(0.215, 0.10),
		Vector2(0.222, 0.10), Vector2(0.232, 0.15), Vector2(0.232, 0.15), Vector2(0.236, 0.27),
		Vector2(0.232, 0.39), Vector2(0.232, 0.39), Vector2(0.222, 0.44), Vector2(0.222, 0.44),
		Vector2(0.19, 0.54), Vector2(0.17, 0.54), Vector2(0.165, 0.51), Vector2(0.0, 0.51),
	]), PackedColorArray([wood, wood, wood, hoop, hoop, hoop, wood, wood, wood, hoop, hoop, wood, wood,
		wood.lightened(0.1), wood.darkened(0.3), wood.darkened(0.3)]), 18)
	return mesh


static func _cafe_table() -> MeshBuilder:
	if _prefabs.has("cafe_table"):
		return _prefabs["cafe_table"]
	var mesh := _start("cafe_table")
	mesh.lathe(Vector3.ZERO, PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.18, 0.0), Vector2(0.04, 0.06), Vector2(0.035, 0.48),
		Vector2(0.34, 0.50), Vector2(0.34, 0.54), Vector2(0.0, 0.545),
	]), PackedColorArray([IRON, IRON, IRON, IRON, Color("d98a6a"), Color("d98a6a"), Color("e8a184")]), 16)
	for side: float in [-1.0, 1.0]:
		mesh.cylinder(Vector3(0.52 * side, 0.30, 0), 0.15, 0.05, Color("6f8fb0"), Vector3.ZERO, 12)
		mesh.cylinder(Vector3(0.52 * side, 0.14, 0), 0.035, 0.28, IRON, Vector3.ZERO, 8)
	return mesh
