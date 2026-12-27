extends Control

## An isolated Compatibility 3D viewport that draws the run under the 2D shell.
##
## Read-only: it presents `run_state.gd` (its tiles, food, Lunchboxes, pests
## and Dolce) dressed in each chunk's biome, with parallax backdrops and the
## biome's sky, and reports where the camera's left edge is, so the model can
## stop her walking past it. The camera only ever scrolls forward (DESIGN §4.7).

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
const ChunkLibrary = preload("res://games/dolces_adventure/chunk_library.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const Daylight = preload("res://games/dolces_adventure/world/daylight.gd")
const DolceModel = preload("res://games/dolces_adventure/world/dolce_model.gd")
const State = preload("res://games/dolces_adventure/run_state.gd")
const Pests = preload("res://games/dolces_adventure/pests.gd")
const FoodModels = preload("res://games/dolces_adventure/world/food_models.gd")
const PestModels = preload("res://games/dolces_adventure/world/pest_models.gd")
const PawParticles = preload("res://games/dolces_adventure/world/paw_particles.gd")
const BiomeProps = preload("res://games/dolces_adventure/world/biome_props.gd")
const Backdrops = preload("res://games/dolces_adventure/world/backdrops.gd")
const TerrainModels = preload("res://games/dolces_adventure/world/terrain_models.gd")
const RunSky = preload("res://games/dolces_adventure/world/run_sky.gd")

## How much of the run fits on screen, in tiles, before the aspect decides.
const VISIBLE_TILES_WIDE := 15.0
## Narrow enough that Dolce reads on a phone, wide enough for a five-tile pit
## and its landing to fit ahead of her.
const VISIBLE_TILES_WIDE_PORTRAIT := 9.0
const VISIBLE_TILES_HIGH := 8.5
## Short screens may show fewer vertical tiles, but never shrink Dolce below
## a readable silhouette. The horizontal preview of pits still takes priority.
const MIN_PHYSICAL_TILE_SIZE := 30.0
## Dolce sits left of centre, so more of what is coming is on screen: ten and
## a half tiles of a landscape frame, more than a second at a full sprint.
const LOOK_AHEAD := 0.20
## The seam row's surface rests this far down the screen while she runs.
const GROUND_LINE := 0.72
## A slight downward tilt, so the tops of ledges and platforms read.
const CAMERA_OFFSET := Art.SIDE_VIEW
const CHASE_OFFSET := Art.CHASE_VIEW
const MAX_RENDER_WIDTH := 1920
const MAX_RENDER_HEIGHT := 1600
## Food turns slowly on the spot so it reads as a pickup; reduced motion parks it.
const FOOD_SPIN := 1.6
const FOOD_PARKED_ANGLE := 0.5
## One puff of dust behind her paws every this many metres at a run.
const FOOTSTEP_METRES := 0.45
const FOOTSTEP_SPEED := 150.0
const DUST := Color(0.92, 0.87, 0.79, 0.7)
const FEATHERS := Color(0.97, 0.97, 0.98, 0.9)
## Sparkles are thrown this far in front of her, or her own body would hide them.
const IN_FRONT := 0.45
## The pigeon's waddle, a decoration reduced motion parks.
const WADDLE_HZ := 2.2
## A sliding robo-vac spins like a kicked shell; a scurrying squirrel bolts.
const VAC_SPIN := 14.0
const SCURRY_METRES := 2.5
## Columns of open gap drawn behind the start, past any frame's left edge.
const LEAD_IN_TILES := 16
## Backdrop tiles recycled per layer as the camera moves.
const BACKDROP_POOL := 4
## The land from the playfield's back edge to the foot of the far backdrop.
const FAR_GROUND_DEPTH := 15.5
## Distance haze: from just behind the playfield to well past the backdrop, in
## metres from the camera.
const HAZE_FROM := 34.0
const HAZE_TO := 78.0
## Chase looks along the course, so its far end is that much deeper.
const CHASE_HAZE_EXTRA := 16.0
## She is drawn well over life size, feet still inside her hit box, so the star
## of the game is not also the smallest thing in it. What a hit is measured
## against stays smaller than what is drawn, which only ever favours her; under a
## low tile she ducks (`dolce_model.gd`).
const DOLCE_SCALE := 1.6
## The highest that ever draws above her paws, in design units: Full, mid-leap, in
## a party hat. Her hit box is 16.
const TALLEST := 42.5
const SHADOW_RADIUS := 0.32
## Time a frame may spend building the next biomes' models; see `_warm_up()`.
const WARM_UP_MSEC := 3.0
## Clouds drift, in metres a second of their own layer; reduced motion parks them.
const CLOUD_DRIFT := 0.22

var state: State
var reduced_motion := false
var intense_effects := true
var day_night_enabled := true
var chase_camera := false
## The camera centre, in simulation units.
var camera := Vector2.ZERO
var world_viewport: SubViewport
var world_camera: Camera3D
var world: Node3D
var dolce: DolceModel
var particles: PawParticles
var daylight: Daylight
## One baked chunk (terrain, props and glow) per live chunk, by its first
## column, so placing a chunk or opening a Lunchbox re-bakes one chunk.
var _chunk_meshes: Dictionary[int, Node3D] = {}
## Every live chunk: `{column, width, biome, gate}`.
var _chunks: Array[Dictionary] = []
var _glow: StandardMaterial3D
var _halo: StandardMaterial3D
var _toy: StandardMaterial3D
var _sky: RunSky
## Each layer's node, its recycled tiles and its meshes by biome.
var _backdrops: Dictionary[String, Node3D] = {}
var _backdrop_tiles: Dictionary[String, Array] = {}
var _backdrop_meshes: Dictionary[String, Dictionary] = {}
## Models still to be built before a later biome needs them.
var _warm_up_jobs: Array[Callable] = []
var _far_ground: MeshInstance3D
var _far_ground_finish: StandardMaterial3D
## Pixels at the bottom of this control covered by touch buttons.
var bottom_inset := 0.0
## The counters cover the upper edge; keep essential jump/fall poses below them.
var top_inset := 0.0
var _finish: StandardMaterial3D
var _items: Dictionary[Vector2i, MeshInstance3D] = {}
var _pests: Dictionary[int, MeshInstance3D] = {}
var _shadow: MeshInstance3D
var _image: TextureRect
var _zoom := 1.0
## The canonical Side boundary, identical in both views: an optional camera
## cannot change the run's physical clamp or its streamed course window.
var _left := -INF
var _camera_ready := false
var _footstep_left := FOOTSTEP_METRES


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	world_viewport = SubViewport.new()
	world_viewport.name = "RunViewport"
	world_viewport.own_world_3d = true
	world_viewport.gui_disable_input = true
	world_viewport.msaa_3d = Viewport.MSAA_4X
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.size = Vector2i(1280, 720)
	add_child(world_viewport)
	world = Node3D.new()
	world.name = "RunWorld"
	world_viewport.add_child(world)
	daylight = Daylight.new(world)
	# The run draws its own sky; see `run_sky.gd` for why.
	daylight.environment.background_mode = Environment.BG_COLOR
	daylight.environment.fog_enabled = true
	daylight.environment.fog_mode = Environment.FOG_MODE_DEPTH
	daylight.environment.fog_density = 0.85
	daylight.environment.fog_sun_scatter = 0.0
	_finish = Art.material()
	_glow = Art.glow_material()
	_halo = Art.halo_material()
	_toy = Art.toy_material()
	for layer: String in Backdrops.LAYERS:
		_add_backdrop(layer)
	_far_ground = MeshInstance3D.new()
	_far_ground.name = "FarGround"
	var strip := BoxMesh.new()
	strip.size = Vector3(400.0, 0.1, FAR_GROUND_DEPTH)
	_far_ground.mesh = strip
	_far_ground_finish = StandardMaterial3D.new()
	_far_ground.material_override = _far_ground_finish
	_far_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(_far_ground)
	dolce = DolceModel.new()
	dolce.scale = Vector3.ONE * DOLCE_SCALE
	world.add_child(dolce)
	for part in dolce.find_children("*", "MeshInstance3D", true, false):
		_light_as_hero(part as MeshInstance3D)
	particles = PawParticles.new()
	particles.reduced_motion = reduced_motion
	world.add_child(particles)
	_shadow = MeshInstance3D.new()
	_shadow.name = "BlobShadow"
	var disc := CylinderMesh.new()
	disc.top_radius = SHADOW_RADIUS
	disc.bottom_radius = SHADOW_RADIUS
	disc.height = 0.004
	disc.radial_segments = 20
	disc.rings = 1
	_shadow.mesh = disc
	_shadow.material_override = Art.flat_material(Art.SHADOW)
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(_shadow)
	world_camera = Camera3D.new()
	world_camera.name = "SideCamera"
	world_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	world_camera.near = 0.1
	world_camera.far = 250.0
	world_camera.current = true
	world.add_child(world_camera)
	_sky = RunSky.new()
	world_camera.add_child(_sky)
	_image = TextureRect.new()
	_image.name = "WorldImage"
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.texture = world_viewport.get_texture()
	add_child(_image)
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_resize_world)
	_resize_world()
	if state != null:
		if _chunks.is_empty():
			_chunks = _whole_grid()
		rebuild_terrain()


func _add_backdrop(layer: String) -> void:
	var holder := Node3D.new()
	holder.name = "Backdrop" + layer.capitalize()
	holder.scale = Vector3.ONE * float(Backdrops.LAYERS[layer]["scale"])
	world.add_child(holder)
	_backdrops[layer] = holder
	_backdrop_tiles[layer] = []
	for index in BACKDROP_POOL:
		var tile := _layered_node("Tile%d" % index, ["Lit", "Glow", "Halo"])
		for part: MeshInstance3D in tile.get_children():
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(tile)
		_backdrop_tiles[layer].append(tile)


## A node with one mesh per finish, named after it.
func _layered_node(node_name: String, layers: Array[String]) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	for layer in layers:
		var part := MeshInstance3D.new()
		part.name = layer
		part.material_override = {"Glow": _glow, "Halo": _halo}.get(layer, _finish)
		if layer == "Glow" or layer == "Halo":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(part)
	return holder


## Puts a mesh on the layer the hero light also falls on.
static func _light_as_hero(part: MeshInstance3D) -> void:
	part.layers = 1 | Daylight.HERO_LAYER


## Points the view at a run, and snaps the camera to it on the next frame.
## `chunks` are the live chunks as `{column, width, biome, gate}`; without
## them the whole grid is baked as one Backyard stretch.
func configure(run: State, chunks: Array[Dictionary] = []) -> void:
	var fresh := run != state
	state = run
	_camera_ready = false
	if fresh:
		if particles != null:
			particles.clear()
		for node: Node3D in _items.values() + _pests.values() + _chunk_meshes.values():
			node.queue_free()
		_items.clear()
		_pests.clear()
		_chunk_meshes.clear()
		_chunks.clear()
	if fresh:
		_chunks = chunks.duplicate() if not chunks.is_empty() else _whole_grid()
	if is_inside_tree():
		# A respawn re-frames the same run; only a new run needs re-baking.
		if fresh:
			rebuild_terrain()
			_queue_warm_up()
			daylight.set_palette(BiomeProps.palette(state.biome)["sky"], true)
		present(0.0)


## A biome's models are sculpted the first time they are wanted, which mid-run
## would be a stutter at its gate. An endless run lines them all up here, and
## `_warm_up()` works through the list from the countdown on.
func _queue_warm_up() -> void:
	_warm_up_jobs.clear()
	# A stage never leaves the biome it has just been built in.
	if is_finite(state.goal_x):
		return
	var biomes := ChunkLibrary.Biome.values()
	for step in range(1, biomes.size()):
		var biome: int = biomes[(biomes.find(state.biome) + step) % biomes.size()]
		for layer: String in [Backdrops.FAR, Backdrops.MIDDLE]:
			_warm_up_jobs.append(_backdrop_for.bind(layer, biome))
		_warm_up_jobs.append(FoodModels.mesh_for.bind(State.BURGER, biome))
		_warm_up_jobs.append_array(TerrainModels.warm_up(biome, BiomeProps.palette(biome)))
		_warm_up_jobs.append_array(BiomeProps.warm_up(biome))
	for kind: String in [Pests.PIGEON, Pests.GNOME, Pests.SQUIRREL, Pests.ROBO_VAC, Pests.SEAGULL,
			Pests.HOT_SAUCE]:
		_warm_up_jobs.append(PestModels.mesh_for.bind(kind))
	set_process(true)


## Only the warm-up runs on the view's own clock, because the countdown, when
## nothing else moves, is the time to do it. The run itself calls `present()`.
func _process(_delta: float) -> void:
	_warm_up()


func _warm_up() -> void:
	var started := Time.get_ticks_usec()
	while not _warm_up_jobs.is_empty() and Time.get_ticks_usec() - started < WARM_UP_MSEC * 1000.0:
		(_warm_up_jobs.pop_front() as Callable).call()
	set_process(not _warm_up_jobs.is_empty())


## One layer's meshes, built once. The clouds are the same everywhere; every
## other layer is per biome.
func _backdrop_for(layer: String, biome: int) -> Dictionary:
	var key := layer if layer == Backdrops.CLOUDS else "%s_%d" % [layer, biome]
	if not _backdrop_meshes.has(key):
		_backdrop_meshes[key] = Backdrops.tile(layer, biome)
	return _backdrop_meshes[key]


## Matches the baked chunks to the live ones: new chunks are baked, freed ones
## dropped, and the rest left alone.
func sync_chunks(chunks: Array[Dictionary]) -> void:
	_chunks = chunks.duplicate()
	if world == null or state == null:
		return
	var live := {}
	for chunk in _chunks:
		live[int(chunk["column"])] = true
		if not _chunk_meshes.has(int(chunk["column"])):
			_bake(chunk)
	for column: int in _chunk_meshes.keys():
		if not live.has(column):
			_chunk_meshes[column].queue_free()
			_chunk_meshes.erase(column)


## Re-bakes the chunk holding `column`, as when a Lunchbox there is opened.
func rebuild_chunk_at(column: int) -> void:
	var chunk := _chunk_at(column)
	if not chunk.is_empty():
		_bake(chunk)


func _chunk_at(column: int) -> Dictionary:
	for chunk in _chunks:
		if column >= int(chunk["column"]) and column < int(chunk["column"]) + int(chunk["width"]):
			return chunk
	return {}


## Re-bakes every live chunk.
func rebuild_terrain() -> void:
	if world == null or state == null:
		return
	for node: Node3D in _chunk_meshes.values():
		node.queue_free()
	_chunk_meshes.clear()
	sync_chunks(_chunks)


## Terrain, props, lamps and their light for one chunk, each a single surface.
func _bake(chunk: Dictionary) -> void:
	var column := int(chunk["column"])
	var holder: Node3D = _chunk_meshes.get(column)
	if holder == null:
		holder = _layered_node("Chunk_%d" % column, ["Terrain", "Props", "Glow", "Halo"])
		world.add_child(holder)
		_chunk_meshes[column] = holder
	var biome := int(chunk.get("biome", ChunkLibrary.Biome.BACKYARD))
	var width := int(chunk["width"])
	# The course starts at a real edge: behind it is a gap, and drawn as one.
	var lead_in := LEAD_IN_TILES if column <= 0 else 0
	(holder.get_node("Terrain") as MeshInstance3D).mesh = terrain_mesh(state.grid, column - lead_in,
		width + lead_in, biome)
	var props := BiomeProps.props(state.grid, biome, column, width, bool(chunk.get("gate", false)),
		state.goal_x)
	(holder.get_node("Props") as MeshInstance3D).mesh = props["lit"]
	(holder.get_node("Glow") as MeshInstance3D).mesh = props["glow"]
	(holder.get_node("Halo") as MeshInstance3D).mesh = props["halo"]


func _whole_grid() -> Array[Dictionary]:
	var columns := Vector2i(1 << 30, -(1 << 30))
	for cell in state.grid.cells():
		columns = Vector2i(mini(columns.x, cell.x), maxi(columns.y, cell.x))
	if columns.y < columns.x:
		return []
	return [{
		"column": columns.x, "width": columns.y - columns.x + 1,
		"biome": state.biome, "gate": false,
	}]


## One surface for `width` columns from `first`, dressed for `biome`.
static func terrain_mesh(
	grid: Grid, first: int, width: int, biome: int = ChunkLibrary.Biome.BACKYARD
) -> ArrayMesh:
	var mesh := MeshBuilder.new()
	TerrainModels.bake(mesh, grid, first, width, biome, BiomeProps.palette(biome))
	return mesh.finish(false)


## The camera's left edge in simulation units; the model clamps Dolce to it.
## Before the first framed picture there is no edge yet.
func left_edge() -> float:
	return _left if _camera_ready else -INF


func set_chase_camera(value: bool) -> void:
	chase_camera = value
	present(0.0)


func present(delta: float) -> void:
	if state == null or world == null:
		return
	var moving_delta := 0.0 if get_tree().paused else delta
	dolce.present(state, moving_delta, reduced_motion)
	_present_footsteps(moving_delta)
	particles.advance(moving_delta)
	_present_items()
	_present_pests()
	_present_shadow()
	_present_camera(moving_delta)
	var light_time := state.elapsed if day_night_enabled and not reduced_motion else 0.0
	var colours := BiomeProps.palette(state.biome)
	daylight.set_palette(colours["sky"], reduced_motion)
	daylight.advance(moving_delta)
	daylight.set_elapsed(light_time)
	# Lamps bloom as it gets dark; by day they are only a hint.
	_halo.albedo_color.a = maxf(float(colours.get("halo", 0.0)), lerpf(0.12, 1.0, daylight.darkness))
	_present_backdrop()


## Shows one run event: Dolce's reaction and its puff of dust, crumbs, feathers
## or sparkles. Read-only, like everything else here.
func react(event: Dictionary) -> void:
	if dolce == null or state == null:
		return
	var feet := Art.world_point(state.position)
	var cell: Vector2i = event.get("cell", Vector2i.ZERO)
	var at := Art.world_point((Vector2(cell) + Vector2(0.5, 0.5)) * Grid.TILE)
	match str(event.get("kind", "")):
		"jump":
			particles.burst(feet, 3, DUST, 0.12, 0.35, 0.2, 0.35)
		"land":
			dolce.react("land")
			var impact := clampf(float(event.get("speed", 0.0)) / 1200.0, 0.3, 1.0)
			particles.burst(feet, roundi(4 + 4 * impact), DUST, 0.14 * impact + 0.06,
				0.7 * impact, 0.35, 0.45)
		"stomp":
			dolce.react("stomp")
			particles.burst(feet + Vector3(0, -0.1, 0), 8, FEATHERS, 0.1, 0.9, 0.8, 0.5)
			_sparkle(feet, 5, Art.CREAM, 2.0)
		"eat":
			dolce.react("eat")
			particles.burst(at, 5, FoodModels.BUN, 0.09, 0.6, 0.7, 0.4)
			_sparkle(at, 5, Art.MUSTARD, 1.7)
		"lunchbox":
			_sparkle(at + Vector3(0, 0.55, 0), 5, Art.CREAM, 1.9)
		"full":
			_sparkle(feet + Vector3(0, 0.40, 0), 9, Art.MUSTARD, 3.0)
		"heart":
			_float_hearts(feet, 4, 2.6)
		"goal":
			_float_hearts(feet, 7, 4.0)
			_sparkle(feet + Vector3(0, 0.40, 0), 9, Art.MUSTARD, 3.0)
		"hurt", "shrink":
			dolce.react("hurt")


func _sparkle(at: Vector3, count: int, color: Color, speed: float) -> void:
	particles.burst(at + Vector3(0, 0, IN_FRONT), count, color, 0.24, speed, 0.8, 0.6,
		PawParticles.SPARKLE)


## Above her ears, so they never cover the face they are for.
func _float_hearts(feet: Vector3, count: int, speed: float) -> void:
	particles.burst(feet + Vector3(0, 0.85, IN_FRONT), count, Art.PINK, 0.28, speed, 1.5, 1.1,
		PawParticles.HEART)


func set_reduced_motion(value: bool) -> void:
	reduced_motion = value
	if particles != null:
		particles.reduced_motion = value
		if value:
			particles.clear()
	present(0.0)


func set_intense_effects(value: bool) -> void:
	intense_effects = value


func set_day_night_enabled(value: bool) -> void:
	day_night_enabled = value
	present(0.0)


## Food appears when it is in the model and goes when it is eaten, including a
## Big Burger popped out of a Lunchbox mid-run.
func _present_items() -> void:
	for cell: Vector2i in _items.keys():
		if not state.items.has(cell):
			_items[cell].queue_free()
			_items.erase(cell)
	var angle := FOOD_PARKED_ANGLE if reduced_motion else state.elapsed * FOOD_SPIN
	for cell: Vector2i in state.items:
		if not _items.has(cell):
			var food := MeshInstance3D.new()
			food.name = "%s_%d_%d" % [state.items[cell], cell.x, cell.y]
			var chunk := _chunk_at(cell.x)
			food.mesh = FoodModels.mesh_for(state.items[cell],
				int(chunk.get("biome", ChunkLibrary.Biome.BACKYARD)))
			food.material_override = _toy
			_light_as_hero(food)
			food.position = Art.world_point((Vector2(cell) + Vector2(0.5, 0.5)) * Grid.TILE)
			world.add_child(food)
			_items[cell] = food
		_items[cell].rotation.y = angle


## Pests turn to face the way they walk; a stomped one shrinks into its puff,
## or simply vanishes under reduced motion.
func _present_pests() -> void:
	var live := {}
	for pest: Dictionary in state.pests.list:
		var id: int = pest["id"]
		live[id] = true
		if not _pests.has(id):
			var body := MeshInstance3D.new()
			body.name = "%s_%d" % [pest["kind"], id]
			body.mesh = PestModels.mesh_for(pest["kind"])
			body.material_override = PestModels.finish_for(pest["kind"], _toy)
			_light_as_hero(body)
			world.add_child(body)
			_pests[id] = body
		var node := _pests[id]
		node.position = Art.world_point(pest["position"])
		node.rotation = Vector3(0.0, 0.0 if int(pest["facing"]) > 0 else PI, 0.0)
		node.scale = Vector3.ONE
		node.visible = true
		if pest["alive"]:
			_pose_pest(node, pest, id)
		else:
			_pose_exit(node, pest)
	for id: int in _pests.keys():
		if not live.has(id):
			_pests[id].queue_free()
			_pests.erase(id)


## Each pest's living pose: the pigeon's waddle, a robo-vac on its back or
## spinning across the ground. Decoration parks under reduced motion; a vac's
## flip does not, because it says the vac is safe to touch.
func _pose_pest(node: MeshInstance3D, pest: Dictionary, id: int) -> void:
	match str(pest["kind"]):
		Pests.PIGEON:
			if pest["active"] and not reduced_motion:
				var step := sin(state.elapsed * TAU * WADDLE_HZ + id)
				node.rotation.z = step * 0.14
				node.position.y += absf(step) * 0.025
		Pests.ROBO_VAC:
			if pest["state"] != "walk":
				node.rotation.x = PI
				node.position.y += 0.2
				if pest["state"] == "sliding" and not reduced_motion:
					node.rotation.y = state.elapsed * VAC_SPIN


## How a stomped pest leaves: a puff that squashes away, a squirrel bolting
## off-screen, a bottle's lid popping. Reduced motion just removes it.
func _pose_exit(node: MeshInstance3D, pest: Dictionary) -> void:
	var left := float(pest["poof"]) / Pests.POOF_SECONDS
	node.visible = not reduced_motion and left > 0.0
	match str(pest["exit"]):
		Pests.SCURRY:
			node.position.x += (1.0 - left) * SCURRY_METRES * int(pest["facing"]) * -1.0
			node.rotation.y += PI
		Pests.POP:
			node.scale = Vector3(1.0 + (1.0 - left) * 0.3, left, 1.0 + (1.0 - left) * 0.3)
		_:
			node.scale = Vector3(1.0 + (1.0 - left) * 0.4, left, 1.0 + (1.0 - left) * 0.4)


## Every backdrop layer scrolls at its own fraction of the playfield's speed:
## real geometry, recycled tile by tile, in the biome she is in.
func _present_backdrop() -> void:
	if not _camera_ready or _backdrops.is_empty():
		return
	var focus := camera.x * Art.WORLD_SCALE
	var ground := Art.world_point(Vector2(0.0, ChunkLibrary.SEAM_ROW * Grid.TILE)).y
	_far_ground.position = Vector3(focus, ground + BiomeProps.BEYOND - 0.05,
		-Art.GROUND_DEPTH * 0.5 - FAR_GROUND_DEPTH * 0.5)
	_far_ground_finish.albedo_color = BiomeProps.far_ground(state.biome)
	var view := size / maxf(_zoom, 0.0001) * Art.WORLD_SCALE
	var drift := 0.0 if reduced_motion else state.elapsed * CLOUD_DRIFT
	for layer: String in _backdrops:
		var traits: Dictionary = Backdrops.LAYERS[layer]
		var scale_down := float(traits["scale"])
		var parallax := float(traits["parallax"])
		var depth := float(traits["depth"])
		var slide := drift if layer == Backdrops.CLOUDS else 0.0
		var lift := float(traits["lift"])
		if layer == Backdrops.CLOUDS:
			# Clouds keep their height in the frame, however far the view tilts.
			var offset := CHASE_OFFSET if chase_camera else CAMERA_OFFSET
			lift += depth * offset.y / Vector2(offset.x, offset.z).length()
		_backdrops[layer].position = Vector3(focus * (1.0 - parallax) - slide,
			ground + BiomeProps.BEYOND + lift, depth)
		var meshes := _backdrop_for(layer, state.biome)
		# In the layer's own, unscaled space: what is on screen, tile by tile.
		# The angled Chase view looks further ahead the deeper a layer is.
		var lean := -CHASE_OFFSET.x / CHASE_OFFSET.z * -depth if chase_camera else 0.0
		var from := (focus * parallax + slide + lean - view.x * 0.5) / scale_down
		var first := floori(from / Backdrops.TILE)
		for index in BACKDROP_POOL:
			var tile: Node3D = _backdrop_tiles[layer][index]
			tile.position = Vector3((first + index) * Backdrops.TILE, 0.0, 0.0)
			(tile.get_node("Lit") as MeshInstance3D).mesh = meshes["lit"]
			(tile.get_node("Glow") as MeshInstance3D).mesh = meshes["glow"]
			(tile.get_node("Halo") as MeshInstance3D).mesh = meshes["halo"]
	# Where the far backdrop meets the land, as a fraction of the frame.
	var foot := world_camera.global_transform.affine_inverse() \
		* Vector3(focus, ground, float(Backdrops.LAYERS[Backdrops.FAR]["depth"]))
	_sky.present(view, daylight, 0.5 - foot.y / maxf(view.y, 0.001),
		0.0 if reduced_motion else focus * 0.002)


## A puff behind her paws for every stretch of ground she runs, never while
## she walks slowly or flies.
func _present_footsteps(delta: float) -> void:
	if not state.grounded or absf(state.velocity.x) < FOOTSTEP_SPEED or state.over:
		return
	_footstep_left -= absf(state.velocity.x) * Art.WORLD_SCALE * delta
	if _footstep_left > 0.0:
		return
	_footstep_left = FOOTSTEP_METRES
	var behind := Vector2(state.position.x - 8.0 * state.facing, state.position.y)
	particles.burst(Art.world_point(behind, 0.05), 1, DUST, 0.11, 0.15, 0.25, 0.4)


## Projects a simulation point to this control's pixels, for HUD and tests.
func project_point(point: Vector2) -> Vector2:
	if world_camera == null or world_viewport == null:
		return Vector2.ZERO
	var pixel := world_camera.unproject_position(Art.world_point(point))
	return pixel * size / Vector2(world_viewport.size)


## The blob sits on the first surface below her paws and shrinks with height,
## so how far she is above a pit always reads (DESIGN §7.1).
func _present_shadow() -> void:
	var surface := _surface_below(state.position)
	_shadow.visible = is_finite(surface)
	if not _shadow.visible:
		return
	var height := (surface - state.position.y) / Grid.TILE
	var spread := clampf(1.0 - height * 0.12, 0.45, 1.0)
	_shadow.position = Art.world_point(Vector2(state.position.x, surface)) + Vector3(0, 0.012, 0)
	_shadow.scale = Vector3(spread, 1.0, spread)


func _surface_below(feet: Vector2) -> float:
	var column := floori(feet.x / Grid.TILE)
	for row in range(floori((feet.y - 0.001) / Grid.TILE), state.grid.bottom_row + 1):
		var surface := state.grid.surface_y(Vector2i(column, row), feet.x)
		if surface >= feet.y - 0.01 and is_finite(surface):
			return surface
	return INF


func _present_camera(delta: float) -> void:
	# Before layout the control has no size, and a zoom taken from it would
	# throw the forward-only edge far ahead of her for good.
	if size.x < 1.0 or size.y < 1.0:
		return
	var portrait := size.y > size.x * 0.95
	var wide := VISIBLE_TILES_WIDE_PORTRAIT if portrait else VISIBLE_TILES_WIDE
	var readable_zoom := MIN_PHYSICAL_TILE_SIZE / (Grid.TILE * maxf(physical_scale(self), 0.01))
	_zoom = minf(size.x / (wide * Grid.TILE),
		maxf(size.y / (VISIBLE_TILES_HIGH * Grid.TILE), readable_zoom))
	var view_size := size / _zoom
	# Forward only: the left edge never scrolls back toward the start. It is the
	# edge, not the centre, that is kept, so a narrower window after a resize or
	# a rotation can never leave the edge ahead of her.
	var trailing := state.position.x - view_size.x * (0.5 - LOOK_AHEAD)
	_left = trailing if not _camera_ready else maxf(_left, trailing)
	camera.x = _left + view_size.x * 0.5
	var seam := ChunkLibrary.SEAM_ROW * Grid.TILE
	# Lift the ground line clear of any touch buttons along the bottom edge.
	var clear := 1.0 - (bottom_inset + 12.0) / size.y if bottom_inset > 0.0 else 1.0
	var ground_line := minf(GROUND_LINE, clear)
	var target_y := seam - view_size.y * (ground_line - 0.5)
	# Rise with her only once she nears the top of the frame, or her ears the
	# counters: on a short screen those come first, even with her paws down.
	var highest := maxf(size.y * 0.2 / _zoom + State.BODY_SIZE.y, top_inset / _zoom + TALLEST)
	target_y += minf(0.0, state.position.y - highest - (target_y - view_size.y * 0.5))
	# A zero-step redraw is a layout/settings change, which must frame at once.
	if reduced_motion or not _camera_ready or is_zero_approx(delta):
		camera.y = target_y
	else:
		camera.y = lerpf(camera.y, target_y, 1.0 - exp(-delta * 5.0))
	_camera_ready = true
	var focus := Art.world_point(camera)
	world_camera.size = view_size.y * Art.WORLD_SCALE
	var offset := CHASE_OFFSET if chase_camera else CAMERA_OFFSET
	world_camera.position = focus + offset
	world_camera.look_at(focus, Vector3.UP)
	var deeper := CHASE_HAZE_EXTRA if chase_camera else 0.0
	daylight.environment.fog_depth_begin = HAZE_FROM + deeper
	daylight.environment.fog_depth_end = HAZE_TO + deeper
	if chase_camera:
		# Preserve Side's ground anchor at Dolce's x. Otherwise the angled
		# ground plane would drop her behind touch controls on a wide phone.
		var up := world_camera.basis.y
		var ground := Art.world_point(Vector2(state.position.x, seam))
		var side_up := CAMERA_OFFSET.z / CAMERA_OFFSET.length()
		focus.y += (up.dot(ground - focus) - (ground.y - focus.y) * side_up) / up.y
		world_camera.position = focus + offset
		world_camera.look_at(focus, Vector3.UP)


## Physical pixels per design pixel for whatever viewport `node` is drawn in.
## Measures that viewport rather than the OS window, which is the same thing
## in the game but not when the scene is hosted in a `SubViewport`.
static func physical_scale(node: Node) -> float:
	var viewport := node.get_viewport()
	var physical := Vector2((viewport as Window).size) if viewport is Window \
		else Vector2((viewport as SubViewport).size)
	return physical.x / maxf(viewport.get_visible_rect().size.x, 1.0)


func _resize_world() -> void:
	if world_viewport == null:
		return
	var render_size := size * physical_scale(self)
	if render_size.x > MAX_RENDER_WIDTH:
		render_size *= MAX_RENDER_WIDTH / render_size.x
	if render_size.y > MAX_RENDER_HEIGHT:
		render_size *= MAX_RENDER_HEIGHT / render_size.y
	world_viewport.size = Vector2i(maxi(1, roundi(render_size.x)), maxi(1, roundi(render_size.y)))
	present(0.0)
