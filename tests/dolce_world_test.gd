extends SceneTree

## The run's scenery, headless (DESIGN §7.1, §8): ground, props and backdrops
## as geometry, checked for what a screenshot cannot promise on every seed.
##
## Paws must rest on the turf that is drawn, nothing may stand in the lane she
## runs down, a gap must look like one, every surface must face out, trimming
## must only take what no camera sees, and a chunk must stay inside the vertex
## budget that keeps phones comfortable.

const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const TerrainModels = preload("res://games/dolces_adventure/world/terrain_models.gd")
const BiomeProps = preload("res://games/dolces_adventure/world/biome_props.gd")
const Backdrops = preload("res://games/dolces_adventure/world/backdrops.gd")
const Greenery = preload("res://games/dolces_adventure/world/greenery.gd")
const DolceParts = preload("res://games/dolces_adventure/world/dolce_parts.gd")
const PestModels = preload("res://games/dolces_adventure/world/pest_models.gd")
const FoodModels = preload("res://games/dolces_adventure/world/food_models.gd")
const ChunkLibrary = preload("res://games/dolces_adventure/chunk_library.gd")
const LevelStream = preload("res://games/dolces_adventure/level_stream.gd")
const Pests = preload("res://games/dolces_adventure/pests.gd")
const State = preload("res://games/dolces_adventure/run_state.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
const Art = preload("res://games/dolces_adventure/dolce_art.gd")

## Vertices per column of terrain and props together. The camera shows about
## fifteen columns and four or five chunks are live at once.
const COLUMN_BUDGET := 4000
## A backdrop tile is drawn four times over.
const BACKDROP_BUDGET := 14000
## Half the lane she runs down, in metres either side of the playfield's middle.
const LANE := 0.40

var _failures := PackedStringArray()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_winding()
	_test_turf_is_the_surface()
	_test_gaps_stay_open()
	_test_trim()
	_test_streamed_chunks()
	_test_backdrops()
	_finish()


func _flat(columns: int) -> Grid:
	var rows: Array[String] = ["", "", "", "", "#".repeat(columns), "#".repeat(columns)]
	return Grid.new(rows)


func _points(mesh: ArrayMesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if mesh.get_surface_count() > 0 \
		else PackedVector3Array()


## Godot's front faces wind clockwise; a face wound the other way is a hole.
func _test_winding() -> void:
	var meshes := {}
	for part in ["torso", "belly", "leg_front", "leg_back", "head", "eyes", "ear_near", "ear_far", "tail"]:
		meshes["Dolce's " + part] = DolceParts.mesh_for(part)
	for kind: String in Pests.PROFILES:
		meshes[kind] = PestModels.mesh_for(kind)
	for food: String in [State.BIG_BURGER, State.GOLDEN_BONE]:
		meshes[food] = FoodModels.mesh_for(food)
	for biome: int in ChunkLibrary.Biome.values():
		meshes["biome %d food" % biome] = FoodModels.mesh_for(State.BURGER, biome)
		meshes["biome %d finish" % biome] = BiomeProps.goal_mesh(biome)["lit"]
		var ground := MeshBuilder.new()
		TerrainModels.bake(ground, _flat(6), 0, 6, biome, BiomeProps.palette(biome))
		meshes["biome %d ground" % biome] = ground.finish()
	for variant in 6:
		meshes["tree %d" % variant] = Greenery.tree(variant).finish()
	meshes["bush"] = Greenery.bush(0, Greenery.LEAF, Art.CREAM).finish()
	for title: String in meshes:
		var arrays: Array = (meshes[title] as ArrayMesh).surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var inside_out := 0
		for corner in range(0, indices.size(), 3):
			var a := indices[corner]
			var b := indices[corner + 1]
			var c := indices[corner + 2]
			var face := (points[b] - points[a]).cross(points[c] - points[a])
			if face.length_squared() < 1e-14:
				continue
			face = face.normalized()
			# Smoothed normals lean over at a fold, but never at all three corners.
			if minf(face.dot(normals[a]), minf(face.dot(normals[b]), face.dot(normals[c]))) > 0.05:
				inside_out += 1
		_expect(inside_out * 200 <= indices.size() / 3,
			"%s faces out (%d of %d triangles do not)." % [title, inside_out, indices.size() / 3])


func _test_turf_is_the_surface() -> void:
	var grid := _flat(8)
	var surface := Art.world_point(Vector2(0, ChunkLibrary.SEAM_ROW * Grid.TILE)).y
	for biome: int in ChunkLibrary.Biome.values():
		var mesh := MeshBuilder.new()
		TerrainModels.bake(mesh, grid, 0, 8, biome, BiomeProps.palette(biome))
		var highest := -INF
		var points := _points(mesh.finish(false))
		for corner in range(0, points.size(), 3):
			var face: Array[Vector3] = [points[corner], points[corner + 1], points[corner + 2]]
			if minf(face[0].z, minf(face[1].z, face[2].z)) < LANE \
					and maxf(face[0].z, maxf(face[1].z, face[2].z)) > -LANE:
				highest = maxf(highest, maxf(face[0].y, maxf(face[1].y, face[2].y)))
		_expect(absf(highest - surface) < 0.005,
			"Biome %d: the ground is drawn where paws land (%.3f vs %.3f)." % [biome, highest, surface])
		var props := BiomeProps.props(grid, biome, 0, 8, false)
		var intruders := 0
		for layer: String in ["lit", "glow"]:
			for point in _points(props[layer]):
				intruders += int(absf(point.z) < LANE)
		_expect(intruders == 0, "Biome %d: no prop stands in her lane (%d points)." % [biome, intruders])


## A missing tile draws nothing at the surface, before the start or in a pit.
func _test_gaps_stay_open() -> void:
	var rows: Array[String] = ["", "", "", "", "###..###", "###..###"]
	var grid := Grid.new(rows)
	for biome: int in ChunkLibrary.Biome.values():
		for gap: Vector2i in [Vector2i(3, 2), Vector2i(-6, 6)]:
			var mesh := MeshBuilder.new()
			TerrainModels.bake(mesh, grid, gap.x, gap.y, biome, BiomeProps.palette(biome))
			var surface := Art.world_point(Vector2(0, ChunkLibrary.SEAM_ROW * Grid.TILE)).y
			var points := _points(mesh.finish(false))
			_expect(not points.is_empty(), "Biome %d: a gap shows its depths, not the sky." % biome)
			var highest := -INF
			for point in points:
				if point.z > -Art.GROUND_DEPTH * 0.5 + 0.2:
					highest = maxf(highest, point.y)
			_expect(highest < surface - 0.3,
				"Biome %d: nothing in a gap looks like ground (%.2f)." % [biome, highest - surface])


## Trimming keeps every triangle that either camera or the sun can face.
func _test_trim() -> void:
	var whole := MeshBuilder.new()
	whole.ellipsoid(Vector3.ZERO, Vector3.ONE, Color.WHITE, 24)
	var trimmed := MeshBuilder.new()
	trimmed.stamp(whole, Transform3D.IDENTITY)
	trimmed.trim(Art.SIGHTLINES)
	_expect(_facing(trimmed.finish(false)) == _facing(whole.finish(false)),
		"Trimming never removes a surface that can be seen.")
	_expect(_points(trimmed.finish(false)).size() < _points(whole.finish(false)).size() * 0.85,
		"Trimming does remove the ones that cannot.")
	for sightline in Art.SIGHTLINES:
		_expect(absf(sightline.length() - 1.0) < 0.01, "Sightlines are directions.")
	for pair: Array in [[Art.SIDE_VIEW, 0], [Art.CHASE_VIEW, 1]]:
		_expect((pair[0] as Vector3).normalized().distance_to(Art.VIEWS[pair[1]]) < 0.01 \
			and Art.VIEWS[pair[1]] == Art.SIGHTLINES[pair[1]],
			"The sightlines are where the run's cameras really stand.")


func _facing(mesh: ArrayMesh) -> int:
	var points := _points(mesh)
	var seen := 0
	for corner in range(0, points.size(), 3):
		var face := -(points[corner + 1] - points[corner]).cross(points[corner + 2] - points[corner])
		if face.length_squared() < 1e-14:
			continue
		for view in Art.VIEWS:
			if face.normalized().dot(view) > 0.0:
				seen += 1
				break
	return seen


## Real streamed courses, every biome, ordinary and Hills.
func _test_streamed_chunks() -> void:
	for biome: int in ChunkLibrary.Biome.values():
		for hills: bool in [false, true]:
			var stream := LevelStream.new(77 + biome, biome, {}, hills)
			var state := stream.start()
			while stream.next_column < 140:
				state.place(Vector2((stream.next_column - 2) * Grid.TILE,
					ChunkLibrary.SEAM_ROW * Grid.TILE))
				if not stream.update(state, -INF):
					break
			for chunk in stream.placed:
				var width := int(chunk["width"])
				var ground := MeshBuilder.new()
				TerrainModels.bake(ground, state.grid, chunk["column"], width, chunk["biome"],
					BiomeProps.palette(chunk["biome"]))
				var spent := _points(ground.finish(false)).size()
				var props := BiomeProps.props(state.grid, chunk["biome"], chunk["column"], width,
					chunk["gate"], state.goal_x)
				for layer: String in props:
					spent += _points(props[layer]).size()
				_expect(spent <= COLUMN_BUDGET * width, "Biome %d, column %d: %d vertices a column (%s)." % [
					chunk["biome"], chunk["column"], spent / width, props.keys().map(
						func(layer: String) -> String: return "%s %d" % [layer, _points(props[layer]).size() / width])])


func _test_backdrops() -> void:
	for biome: int in ChunkLibrary.Biome.values():
		for layer: String in Backdrops.LAYERS:
			var meshes := Backdrops.tile(layer, biome)
			var box: AABB = (meshes["lit"] as ArrayMesh).get_aabb()
			_expect(box.size.x > Backdrops.TILE * 0.7,
				"Biome %d: the %s layer fills its tile (%.1f m)." % [biome, layer, box.size.x])
			var spent := 0
			for part: String in meshes:
				spent += _points(meshes[part]).size()
			_expect(spent <= BACKDROP_BUDGET, "Biome %d: %s costs %d vertices." % [biome, layer, spent])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("Dolce world tests passed.")
		quit(0)
		return
	for failure in _failures:
		printerr(failure)
	quit(1)
