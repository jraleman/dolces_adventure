extends SceneTree

## Dolce's rig and particles, headless (DESIGN §7.2, §9.5).
##
## The rig is plain nodes and meshes, so it can be built and posed without a
## window: which pose each run state calls for, her size, the turn toward the
## player, ducking under low tiles, reduced motion holding the decorative pivots
## still, the Full shape, the blink, the tumble and her outfit. The particle
## pool's bounds and the framing of her portraits are checked here too.

const DolceModel = preload("res://games/dolces_adventure/world/dolce_model.gd")
const DolceParts = preload("res://games/dolces_adventure/world/dolce_parts.gd")
const Detail = preload("res://scripts/miniature_detail.gd")
const PawParticles = preload("res://games/dolces_adventure/world/paw_particles.gd")
const State = preload("res://games/dolces_adventure/run_state.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const Options = preload("res://games/dolces_adventure/dolces_adventure_options.gd")
const WorldView = preload("res://games/dolces_adventure/world_view.gd")
const Studio = preload("res://games/dolces_adventure/world/studio.gd")

const FLOOR := Vector2(100.0, 160.0)

var _failures := PackedStringArray()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_parts()
	_test_pose_for()
	_test_size()
	_test_turned_to_player()
	_test_duck()
	_test_poses_differ()
	_test_expression_swaps()
	_test_reduced_motion()
	_test_full_shape()
	_test_blink_and_tumble()
	_test_outfit()
	_test_particles()
	_test_portraits()
	_test_slope_pose()
	_finish()


func _state(velocity := Vector2.ZERO, grounded := true) -> State:
	var rows: Array[String] = ["", "", "", "", "#".repeat(20), "#".repeat(20)]
	var state := State.new(Grid.new(rows), FLOOR)
	state.velocity = velocity
	state.grounded = grounded
	return state


func _model() -> DolceModel:
	var model := DolceModel.new()
	get_root().add_child(model)
	return model


func _test_expression_swaps() -> void:
	var model := _model()
	var state := _state()
	var face := model.get_node("Rig/Torso/Head/HeadMesh") as MeshInstance3D
	var idle := face.mesh
	var material := face.material_override
	model.react("eat")
	model.present(state, 0.0, true)
	var happy := face.mesh
	model.present(state, 0.3, true)
	_expect(happy != idle and face.mesh == idle, "Her treat smile must end with the reaction.")
	state.grounded = false
	state.velocity.y = 600.0
	model.present(state, 0.0, true)
	_expect(face.mesh != idle and face.mesh != happy, "Falling calls for a wide-eyed face.")
	model.set_victory(true)
	model.present(state, 0.0, true)
	_expect(face.mesh == happy and face.material_override == material,
		"Victory reuses the happy portrait without replacing her fade material.")
	var gaze := model.get_node("Rig/Torso/Head/Eyes/EyesMesh") as MeshInstance3D
	_expect(gaze.mesh == DolceParts.mesh_for("eyes" + DolceParts.HAPPY),
		"Her eyes change with her mouth.")
	model.free()


func _test_parts() -> void:
	var model := _model()
	for path in ["Rig/Torso", "Rig/Torso/Head", "Rig/Torso/Head/EarNear",
			"Rig/Torso/Head/EarFar", "Rig/Torso/Tail", "Rig/Torso/Collar",
			"Rig/Torso/FrontNear", "Rig/Torso/FrontFar", "Rig/Torso/BackNear",
			"Rig/Torso/BackFar"]:
		_expect(model.get_node_or_null(path) != null, "The rig has a %s pivot." % path)
	var drawn := model.find_children("*", "MeshInstance3D", true, false).filter(
		func(node: MeshInstance3D) -> bool: return node.mesh != null)
	_expect(drawn.size() <= 12, "Dolce draws in a dozen calls or fewer (%d)." % drawn.size())
	model.free()


func _test_slope_pose() -> void:
	var state := _state()
	state.grid.set_tile(Vector2i(4, 3), Grid.SLOPE_UP)
	var x := 4.5 * Grid.TILE
	state.place(Vector2(x, state.grid.surface_y(Vector2i(4, 3), x + State.BODY_SIZE.x * 0.5)))
	var model := _model()
	var before := state.position
	for facing: int in [1, -1]:
		state.facing = facing
		model.present(state, 0.0, true)
		var rig := model.get_node("Rig") as Node3D
		_expect(signf(rig.rotation.z) == facing and rig.position.y < 0.0,
			"Reduced-motion paws align to the diagonal in either facing direction.")
	_expect(state.position == before and state.elapsed == 0.0,
		"Visual ramp alignment cannot feed back into the body or clock.")
	model.free()


func _test_pose_for() -> void:
	var cases := [
		[_state(), DolceModel.IDLE],
		[_state(Vector2(State.WALK_SPEED, 0)), DolceModel.TROT],
		[_state(Vector2(State.RUN_SPEED, 0)), DolceModel.SPRINT],
		[_state(Vector2(0, -600), false), DolceModel.JUMP],
		[_state(Vector2(0, 40), false), DolceModel.APEX],
		[_state(Vector2(0, 600), false), DolceModel.FALL],
	]
	for case: Array in cases:
		_expect(DolceModel.pose_for(case[0]) == case[1], "pose_for gives %s." % case[1])
	var over := _state()
	over.over = true
	_expect(DolceModel.pose_for(over) == DolceModel.TUMBLE, "A finished run tumbles.")
	_expect(DolceModel.pose_for(over, true) == DolceModel.SIT, "Victory sits, whatever else.")


## DESIGN §2: about 0.6 m long and 0.45 m tall to the ear tips.
func _test_size() -> void:
	var model := _model()
	model.present(_state(), 0.0, true)
	var bounds := _bounds(model)
	_expect(bounds.size.x > 0.5 and bounds.size.x < 0.7,
		"She is about half a metre long (%.2f)." % bounds.size.x)
	_expect(bounds.size.y > 0.4 and bounds.size.y < 0.52,
		"She is as tall as she is long, to the ear tips (%.2f)." % bounds.size.y)
	_expect(absf(bounds.position.y) < 0.03, "Her paws are at the origin (%.3f)." % bounds.position.y)
	model.free()


## Her face is toward the player whichever way she runs, and she turns round by
## way of the player: her tail never crosses the picture.
func _test_turned_to_player() -> void:
	var state := _state(Vector2(State.WALK_SPEED, 0))
	for facing: int in [1, -1]:
		state.facing = facing
		var model := _model()
		model.present(state, 0.0, true)
		var body := model.basis.x
		var head := model.basis * (model.get_node("Rig/Torso/Head") as Node3D).basis.x
		_expect(signf(body.x) == facing and absf(body.x) > 0.9,
			"Facing %d is still plain to see (%.2f)." % [facing, body.x])
		_expect(body.z > 0.2 and head.z > body.z,
			"Her chest opens toward the player and her head further (%.2f, %.2f)." % [body.z, head.z])
		model.free()
	var turning := _model()
	state.facing = 1
	turning.present(state, 0.0, false)
	state.facing = -1
	var nearest := INF
	for _i in 30:
		turning.present(state, 1.0 / 120.0, false)
		nearest = minf(nearest, turning.basis.x.z)
	_expect(turning.basis.x.x < -0.9 and nearest > 0.0, "She turns round facing the player.")
	turning.free()


## She is drawn taller than her body, so a low tile must fold her, not hide her,
## with or without reduced motion.
func _test_duck() -> void:
	var state := _state()
	for column in 20:
		state.grid.set_tile(Vector2i(column, 2), Grid.SOLID)
	var model := _model()
	model.scale = Vector3.ONE * WorldView.DOLCE_SCALE
	model.present(state, 0.0, true)
	_expect(model.get_node("Rig").scale == Vector3.ONE, "A one-tile corridor leaves her standing.")
	state.grounded = false
	state.place(Vector2(FLOOR.x, 3 * Grid.TILE + State.BODY_SIZE.y))
	state.grounded = false
	for motion_reduced: bool in [true, false]:
		model.present(state, 1.0 / 60.0, motion_reduced)
		var room := State.BODY_SIZE.y * Art.WORLD_SCALE
		var top := _highest(model) * WorldView.DOLCE_SCALE
		_expect(top < room + 0.06, "Her head stays out of the tile it bumps (%.2f of %.2f m)."
			% [top, room])
	model.free()


## Jump, apex and fall must read differently even with reduced motion on.
func _test_poses_differ() -> void:
	var shapes := {}
	for pose_state: State in [
		_state(Vector2(0, -600), false), _state(Vector2(0, 40), false),
		_state(Vector2(0, 600), false), _state(Vector2(State.RUN_SPEED, 0)), _state(),
	]:
		var model := _model()
		model.present(pose_state, 0.0, true)
		# A few frames in, so a gait is mid-stride rather than at phase zero.
		for _i in 4:
			model.present(pose_state, 1.0 / 30.0, true)
		shapes[model.pose_name()] = _signature(model)
		model.free()
	var seen := {}
	for pose: String in shapes:
		_expect(not seen.has(shapes[pose]), "%s has a shape of its own." % pose)
		seen[shapes[pose]] = true
	_expect(shapes.size() == 5, "Every pose was reached (%s)." % [shapes.keys()])


func _test_reduced_motion() -> void:
	var model := _model()
	var idle := _state()
	model.present(idle, 0.0, true)
	var before := _decoration(model)
	for _i in 30:
		model.present(idle, 1.0 / 30.0, true)
	_expect(_decoration(model) == before,
		"Reduced motion: no tail wag or ear flop while she stands.")
	var lively := _model()
	var tail_angles := {}
	for _i in 30:
		lively.present(idle, 1.0 / 30.0, false)
		tail_angles[snappedf(lively.get_node("Rig/Torso/Tail").rotation.y, 0.01)] = true
	_expect(tail_angles.size() > 5, "With motion on, an idle tail wags.")
	model.react("land")
	model.present(idle, 0.05, true)
	_expect(model.get_node("Rig").scale == Vector3.ONE, "Reduced motion: no squash on landing.")
	model.free()
	lively.free()


func _test_full_shape() -> void:
	var model := _model()
	var state := _state()
	model.present(state, 0.0, true)
	var normal := _bounds(model).size
	state.full = true
	model.set_victory(false)
	model.present(state, 0.0, true)
	model.present(state, 1.0, true)
	var full := _bounds(model).size
	_expect(full.y > normal.y + 0.005 and full.z > normal.z + 0.01,
		"Full changes her shape, not just a colour (%s vs %s)." % [full, normal])
	model.free()


func _test_blink_and_tumble() -> void:
	var model := _model()
	var state := _state()
	state.invulnerable_left = 1.5 - 1.0 / (2.0 * DolceModel.BLINK_HZ)
	model.present(state, 0.0, false)
	var finish := (model.get_node("Rig/Torso/TorsoMesh") as MeshInstance3D).material_override \
		as ShaderMaterial
	_expect(float(finish.get_shader_parameter("opacity")) < 1.0 and finish.shader != Detail.INK_SHADER,
		"i-frames fade her, never flash a colour.")
	state.invulnerable_left = 0.0
	model.present(state, 0.0, false)
	_expect(finish.shader == Detail.INK_SHADER and finish != Detail.ink(),
		"She is solid again afterwards, in ink of her own.")
	var rig := model.get_node("Rig") as Node3D
	var torso := model.get_node("Rig/Torso") as Node3D
	var standing := torso.position.y
	state.over = true
	state.tumble_left = State.TUMBLE_SECONDS * 0.5
	model.present(state, 0.0, true)
	_expect(is_zero_approx(rig.rotation.z) and torso.position.y < standing - 0.05,
		"Reduced motion flops her on her tummy without the somersault.")
	model.present(state, 0.0, false)
	_expect(rig.rotation.z > PI, "Otherwise she tumbles head over heels.")
	state.tumble_left = 0.0
	model.present(state, 0.0, false)
	_expect(is_equal_approx(rig.rotation.z, TAU) and absf(rig.position.y) < 0.001,
		"and ends the right way up, on the ground.")
	model.free()


## Store items dress her by id: a harness or collar always, a hat and a neck
## piece when given, and anything unknown falls back to her pink harness.
func _test_outfit() -> void:
	var model := _model()
	var collar := model.get_node("Rig/Torso/Collar") as MeshInstance3D
	var hat := model.get_node("Rig/Torso/Head/Hat") as MeshInstance3D
	var neck := model.get_node("Rig/Torso/Neck") as MeshInstance3D
	var harness := collar.mesh
	_expect(harness != null and hat.mesh == null and neck.mesh == null,
		"She starts in her harness, with no hat and nothing at her neck.")
	model.set_outfit(Options.HARNESS_PINK, "", "")
	_expect(collar.mesh == harness, "The harness she starts in is the pink one.")
	model.set_outfit(Options.COLLAR_SPIKED, Options.HAT_CHEF, Options.CAPE_HERO)
	_expect(collar.mesh != harness and hat.mesh != null and neck.mesh != null,
		"A bought collar, hat and cape all show on her.")
	model.set_outfit("not_an_item", "", "")
	_expect(collar.mesh == harness and hat.mesh == null and neck.mesh == null,
		"An unknown collar falls back to the harness; empty slots stay empty.")
	model.set_outfit(Options.HARNESS_PINK, "", Options.CAPE_HERO)
	_expect(collar.mesh != harness, "The harness's bow makes room for a cape.")
	for item: Dictionary in Options.STORE_ITEMS:
		var kind := str(item["kind"])
		model.set_outfit(item["id"] if kind == Options.COLLAR_KIND else Options.HARNESS_PINK,
			item["id"] if kind == Options.HAT_KIND else "",
			item["id"] if kind == Options.BANDANA_KIND else "")
		var worn := collar.mesh if kind == Options.COLLAR_KIND \
			else hat.mesh if kind == Options.HAT_KIND else neck.mesh
		_expect(worn != null, "%s has a model she can wear." % item["id"])
		_expect(_tallest_leap(model) <= WorldView.TALLEST,
			"The camera leaves room for %s under the counters (%.1f)." % [
				item["id"], _tallest_leap(model),
			])
	model.free()


## How high she draws above her paws at the most, in design units: a leap opens
## her out and Full makes her rounder still.
func _tallest_leap(model: DolceModel) -> float:
	var state := _state(Vector2(State.RUN_SPEED, -600.0), false)
	state.full = true
	model.present(state, 0.0, true)
	return _highest(model) * WorldView.DOLCE_SCALE / Art.WORLD_SCALE


func _test_particles() -> void:
	var puffs := PawParticles.new()
	puffs.burst(Vector3.ZERO, 200, Color.WHITE, 0.1, 1.0)
	_expect(puffs.live_count() == PawParticles.POOL, "A burst never grows the pool.")
	for _i in 120:
		puffs.advance(1.0 / 60.0)
	_expect(puffs.live_count() == 0, "Every puff fades out.")
	for shape in PawParticles.SHAPES:
		puffs.burst(Vector3.ZERO, 3, Color.WHITE, 0.1, 1.0, 0.6, 0.5, shape)
	_expect(puffs.live_count() == 3 * PawParticles.SHAPES, "Every shape shares the one pool.")
	_expect(_closest_pair(puffs, 7, PawParticles.HEART) > 0.24,
		"Hearts float up side by side, not in a clump.")
	_expect(_closest_pair(puffs, 9, PawParticles.SPARKLE) > 0.24,
		"Sparkles ring her instead of piling up.")
	puffs.clear()
	puffs.reduced_motion = true
	puffs.burst(Vector3.ZERO, 5, Color.WHITE, 0.1, 1.0)
	_expect(puffs.live_count() == 0, "Reduced motion emits nothing.")
	_expect(puffs.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"Particles never cast shadows.")
	puffs.free()


## A portrait's camera takes in every point of her and still comes close enough
## to fill the card, whatever its shape and wherever the camera stands.
func _test_portraits() -> void:
	var stage := Node3D.new()
	get_root().add_child(stage)
	var model := DolceModel.new()
	stage.add_child(model)
	model.present(_state(), 0.0, true)
	var points := Studio.outline(stage, model)
	_expect(points.size() > 500, "A portrait measures her own shape (%d points)." % points.size())
	var camera := Camera3D.new()
	stage.add_child(camera)
	for aspect: float in [0.6, 1.0, 1.9]:
		for lens: Vector3 in [Vector3(1.0, 0.27, 1.4), Vector3(0.0, 0.1, 1.0), Vector3(1.0, 0.6, 0.0)]:
			Studio.frame(camera, points, lens, 26.0, aspect, 1.0)
			var half := tan(deg_to_rad(camera.fov) * 0.5)
			var reach := 0.0
			for point in camera.transform.affine_inverse() * points:
				reach = maxf(reach, maxf(absf(point.x) / aspect, absf(point.y)) / (half * -point.z))
			_expect(reach <= 1.001, "No part of her is cut off at %.1f (%.3f)." % [aspect, reach])
			_expect(reach >= 0.999, "She reaches the edge of her card at %.1f (%.3f)." % [aspect, reach])
	stage.free()


## How near the two nearest of a burst are once it has opened, at the sizes and
## speeds a stage clear uses.
func _closest_pair(puffs: PawParticles, count: int, shape: int) -> float:
	puffs.clear()
	puffs.burst(Vector3.ZERO, count, Color.WHITE, 0.28, 4.0, 1.5, 1.1, shape)
	for _i in 18:
		puffs.advance(1.0 / 60.0)
	# A headless renderer keeps no instance transforms, so ask the pool itself.
	var spots: Array[Vector3] = []
	for slot in PawParticles.POOL:
		if puffs._ages[slot] < puffs._lifetimes[slot]:
			spots.append(puffs._positions[slot])
	_expect(spots.size() == count, "Every one of a burst is still in the air as it opens.")
	var nearest := INF
	for first in spots.size():
		for second in first:
			nearest = minf(nearest, spots[first].distance_to(spots[second]))
	return nearest


# --------------------------------------------------------------------------


## The model-space box around every mesh, posed.
func _bounds(model: Node3D) -> AABB:
	var total := AABB()
	var first := true
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		var transform := Transform3D.IDENTITY
		var walker: Node = node
		while walker != model:
			transform = (walker as Node3D).transform * transform
			walker = walker.get_parent()
		var box := transform * node.mesh.get_aabb()
		total = box if first else total.merge(box)
		first = false
	return total


## The top of what is drawn, vertex by vertex: a box round a folded ear is taller
## than the ear.
func _highest(model: Node3D) -> float:
	var top := -INF
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		var transform := Transform3D.IDENTITY
		var walker: Node = node
		while walker != model:
			transform = (walker as Node3D).transform * transform
			walker = walker.get_parent()
		for point: Vector3 in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			top = maxf(top, (transform * point).y)
	return top


func _signature(model: Node3D) -> String:
	var parts := PackedStringArray()
	for path in ["Rig/Torso", "Rig/Torso/FrontNear", "Rig/Torso/BackNear", "Rig/Torso/Head",
			"Rig/Torso/Head/EarNear"]:
		parts.append("%.2f" % model.get_node(path).rotation.z)
	return ",".join(parts)


func _decoration(model: Node3D) -> String:
	var tail := model.get_node("Rig/Torso/Tail") as Node3D
	var ear := model.get_node("Rig/Torso/Head/EarNear") as Node3D
	var eyes := model.get_node("Rig/Torso/Head/Eyes") as Node3D
	return "%.4f,%.4f,%.4f,%.4f" % [tail.rotation.y, tail.rotation.z, ear.rotation.z, eyes.scale.y]


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("Dolce model tests passed.")
		quit(0)
		return
	for failure in _failures:
		printerr(failure)
	quit(1)
