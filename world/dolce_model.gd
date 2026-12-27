extends Node3D

## Dolce in the 3D world: a rig of rigid, vertex-coloured parts that reads
## `run_state.gd` and never feeds back into it.
##
## Sculpted in GDScript by `dolce_parts.gd`, so it needs no Blender and its
## poses stay testable headless (owner decision; a GLB could replace the parts
## behind the same calls). Head, eyes, ears, tail, four legs and a collar
## socket each hang off their own pivot, and a pose is just an angle per pivot.
##
## Reduced motion drops the decorative motion (ear flop, tail wag, blinking,
## breathing, squash and stretch, the bounce in her step) but keeps every pose,
## so jump, apex, fall and run still read differently (DESIGN §9.5).

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const Parts = preload("res://games/dolces_adventure/world/dolce_parts.gd")
const Detail = preload("res://scripts/miniature_detail.gd")
const FADING_INK = preload("res://games/dolces_adventure/world/dolce_ink.gdshader")
const State = preload("res://games/dolces_adventure/run_state.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
const OutfitModels = preload("res://games/dolces_adventure/world/outfit_models.gd")
const Options = preload("res://games/dolces_adventure/dolces_adventure_options.gd")

const IDLE := "idle"
const TROT := "trot"
const SPRINT := "sprint"
const JUMP := "jump"
const APEX := "apex"
const FALL := "fall"
const TUMBLE := "tumble"
const SIT := "sit"
const POSES: Array[String] = [IDLE, TROT, SPRINT, JUMP, APEX, FALL, TUMBLE, SIT]

## Vertical speed, in units per second, that separates rising, apex and falling.
const APEX_BAND := 150.0
## Below this she is standing still.
const STILL_SPEED := 8.0
## Full strides a second at a walk and at a sprint. Paws that never slipped would
## need twenty, which at sixty frames a second is only flicker: she bounds
## instead, and her legs can be seen running.
const TROT_HZ := 3.4
const SPRINT_HZ := 4.4
## A storybook cheat. She runs side-on, but her body opens a little toward the
## player and her head a little further, so her face and her harness are in every
## picture. Which way she faces is still plain, and the model never knows.
const BODY_OPEN := 0.38
const HEAD_OPEN := 0.46
## Turning round takes this long; reduced motion turns at once.
const TURN_SECONDS := 0.12
## How fast a pivot settles on its next pose, per second.
const SETTLE_RATE := 18.0
## Full is a shape, not a colour: a round belly and a slightly bigger body.
const FULL_BELLY := Vector3(1.24, 1.92, 1.66)
const FULL_BODY := Vector3(1.05, 1.10, 1.14)
## The i-frame blink: a gentle opacity pulse, never a flash, in either mode.
const BLINK_HZ := 4.0
const BLINK_LOWEST := 0.35
## The flustered tumble: one somersault about her middle with a hop under it,
## over early enough that she is seen flat on her tummy, legs out, at the end.
const TUMBLE_SPIN := 0.72
## A run that ends in mid-air stops there in the rules. She is let down gently.
const COME_DOWN_SECONDS := 0.30
const TUMBLE_HOP := 0.26
const TUMBLE_ABOUT := Vector3(0.0, 0.20, 0.0)
## Her eyes close for this long, this far apart; a hurt squint is steadier.
const EYE_BLINK_SECONDS := 0.13
const EYE_BLINK_EVERY := 3.4
const EYE_SHUT := 0.12
## The idle breath: slow, and small enough to be felt rather than watched.
const BREATH_HZ := 0.55
const BREATH_SWELL := 0.018
## How tall she is drawn, to the tips of her ears and to the top of her head. Both
## are more than the rules' body, so under a low tile, or with her head against a
## Lunchbox, first her ears go down and then she squashes: the alternative is a
## head that disappears into the tile.
const EARS_UP := 0.52
const EARS_DOWN := 0.42
const EARS_FLAT := 1.35
const DUCK_LOWEST := 0.55
## Short reactions to run events, in seconds.
const REACTIONS := {"land": 0.14, "stomp": 0.18, "eat": 0.24, "hurt": 0.4}

## Pivot positions, in metres, with her paws at the origin and her nose at +x.
const TORSO_PIVOT := Vector3(0.0, 0.160, 0.0)
const HEAD_PIVOT := Vector3(0.100, 0.080, 0.0)
const TAIL_PIVOT := Vector3(-0.146, 0.034, 0.0)
const EAR_PIVOT := Vector3(0.008, 0.157, 0.061)
const EYES_PIVOT := Parts.EYE_LINE
const COLLAR_AT := Parts.COLLAR_AT
## How far each ear leans out from upright.
const EAR_SPLAY := 0.34
## Front near, front far, back near, back far; "near" faces the camera.
const LEG_PIVOTS: Array[Vector3] = [
	Vector3(0.070, -0.050, 0.044), Vector3(0.070, -0.050, -0.044),
	Vector3(-0.100, -0.050, 0.044), Vector3(-0.100, -0.050, -0.044),
]
const LEG_NAMES: Array[String] = ["FrontNear", "FrontFar", "BackNear", "BackFar"]
## Sitting, her hind legs fold up into her haunches: this far, on the near side.
const HAUNCH_TUCK := Vector3(0.066, 0.058, 0.010)

var reduced_motion := false
var _rig: Node3D
var _torso: Node3D
var _belly: MeshInstance3D
var _head: Node3D
var _eyes: Node3D
var _tail: Node3D
var _collar: MeshInstance3D
var _hat: MeshInstance3D
var _neck: MeshInstance3D
var _ears: Array[Node3D] = []
var _legs: Array[Node3D] = []
## Her portrait: these two swap meshes with her expression.
var _face: MeshInstance3D
var _gaze: MeshInstance3D
## Her own copy of the collection's ink, so her pulse fades nobody else.
var _finish: ShaderMaterial
var _yaw := 0.0
var _gait := 0.0
var _clock := 0.0
var _pose := IDLE
var _victory := false
var _reaction := ""
var _reaction_left := 0.0
var _snap := true


func _init() -> void:
	name = "Dolce"
	_finish = Detail.ink().duplicate() as ShaderMaterial
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	_torso = _pivot(_rig, "Torso", TORSO_PIVOT)
	_part(_torso, "torso")
	_belly = _part(_torso, "belly")
	for index in LEG_PIVOTS.size():
		_legs.append(_pivot(_torso, LEG_NAMES[index], LEG_PIVOTS[index]))
		_part(_legs[index], "leg_front" if index < 2 else "leg_back")
	_head = _pivot(_torso, "Head", HEAD_PIVOT)
	_face = _part(_head, "head")
	_eyes = _pivot(_head, "Eyes", EYES_PIVOT)
	_gaze = _part(_eyes, "eyes")
	# Bake every expression here, not on the first jump or treat.
	for mood: String in Parts.MOODS:
		Parts.mesh_for("head" + mood)
		Parts.mesh_for("eyes" + mood)
	for side: float in [1.0, -1.0]:
		var ear := _pivot(_head, "EarNear" if side > 0.0 else "EarFar",
			Vector3(EAR_PIVOT.x, EAR_PIVOT.y, EAR_PIVOT.z * side))
		_part(ear, "ear_near" if side > 0.0 else "ear_far")
		_ears.append(ear)
	_tail = _pivot(_torso, "Tail", TAIL_PIVOT)
	_part(_tail, "tail")
	_collar = MeshInstance3D.new()
	_collar.name = "Collar"
	_collar.position = COLLAR_AT
	_collar.material_override = _finish
	_torso.add_child(_collar)
	_neck = MeshInstance3D.new()
	_neck.name = "Neck"
	_neck.position = COLLAR_AT
	_neck.material_override = _finish
	_torso.add_child(_neck)
	_hat = MeshInstance3D.new()
	_hat.name = "Hat"
	_hat.material_override = _finish
	_head.add_child(_hat)
	set_outfit(Options.HARNESS_PINK, "", "")


## Which pose the run state calls for; reactions play on top of it.
static func pose_for(state: State, victory := false) -> String:
	if victory or state.cleared:
		return SIT
	if state.over:
		return TUMBLE
	if not state.grounded:
		if state.velocity.y < -APEX_BAND:
			return JUMP
		return FALL if state.velocity.y > APEX_BAND else APEX
	var speed := absf(state.velocity.x)
	if speed < STILL_SPEED:
		return IDLE
	return TROT if speed <= State.WALK_SPEED + 1.0 else SPRINT


func pose_name() -> String:
	return _pose


## Plays a short reaction to a run event: "land", "stomp", "eat" or "hurt".
func react(kind: String) -> void:
	if REACTIONS.has(kind):
		_reaction = kind
		_reaction_left = REACTIONS[kind]


## The results' and share card's happy sit.
func set_victory(value: bool) -> void:
	_victory = value
	_snap = true


## Dresses her in store items by id: a harness or collar always (her pink harness
## if unknown), a hat and a bandana or cape when given. Looks only: nothing here
## changes how she runs.
func set_outfit(collar_id: String, hat_id: String, neck_id: String) -> void:
	if OutfitModels.item(collar_id).is_empty():
		collar_id = Options.HARNESS_PINK
	_collar.mesh = OutfitModels.collar_mesh(collar_id, neck_id)
	_hat.mesh = OutfitModels.hat_mesh(hat_id)
	_neck.mesh = OutfitModels.neck_mesh(neck_id)


## Feet at the model's bottom centre, facing the way she last moved.
func present(state: State, delta: float, motion_reduced: bool) -> void:
	reduced_motion = motion_reduced
	position = Art.world_point(state.position)
	# Turning round goes by way of the player, never by way of her back.
	var target_yaw := -BODY_OPEN if state.facing > 0 else BODY_OPEN - PI
	_yaw = target_yaw if reduced_motion or delta <= 0.0 \
		else move_toward(_yaw, target_yaw, PI * delta / TURN_SECONDS)
	rotation.y = _yaw
	_clock += delta
	if state.grounded:
		_gait += TAU * _cadence(absf(state.velocity.x)) * delta
	_reaction_left = maxf(0.0, _reaction_left - delta)
	_pose = pose_for(state, _victory)
	_apply(_targets(state), delta)
	var mood := _mood()
	_face.mesh = Parts.mesh_for("head" + mood)
	_gaze.mesh = Parts.mesh_for("eyes" + mood)
	_present_blink(state)
	_present_footing(state)


static func _cadence(speed: float) -> float:
	if speed <= State.WALK_SPEED:
		return TROT_HZ * maxf(speed / State.WALK_SPEED, 0.35)
	return lerpf(TROT_HZ, SPRINT_HZ,
		clampf(inverse_lerp(State.WALK_SPEED, State.RUN_SPEED, speed), 0.0, 1.0))


## Treats and winning please her; falling and being hit alarm her. Faces say
## something the pose already does, so reduced motion keeps them.
func _mood() -> String:
	if _pose == SIT or (_reaction == "eat" and _reaction_left > 0.0):
		return Parts.HAPPY
	if _pose in [FALL, TUMBLE] or (_reaction == "hurt" and _reaction_left > 0.0):
		return Parts.ALERT
	return Parts.CALM


# --------------------------------------------------------------------------
# Poses
# --------------------------------------------------------------------------


## Angles, in radians, for every pivot in the current pose, and how far off its
## usual height her body rides, in metres.
func _targets(state: State) -> Dictionary:
	var legs: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var pose := {
		"pitch": 0.0, "drop": 0.0, "bounce": 0.0, "head": 0.0, "head_turn": 0.0, "ears": 0.0,
		"tail_lift": 0.10, "tail_wag": 0.0, "legs": legs, "haunch": 0.0,
		"squash": Vector3.ONE, "full": state.full, "eyes": 1.0, "duck": 1.0,
	}
	match _pose:
		TROT:
			# Diagonal pairs swing together, like a real trot.
			for index in 4:
				var offset := 0.0 if index in [0, 3] else PI
				legs[index] = sin(_gait + offset) * 0.62
			pose["ears"] = 0.08
			pose["bounce"] = absf(sin(_gait)) * (0.020 if state.full else 0.012)
			pose["tail_wag"] = sin(_clock * 9.0) * 0.30
		SPRINT:
			# A bounding gallop: forelegs and hind legs reach apart, then gather
			# under her, ears streaming.
			for index in 4:
				var offset := (0.0 if index < 2 else PI) + (0.35 if index % 2 == 1 else 0.0)
				legs[index] = sin(_gait + offset) * 0.95
			pose["pitch"] = cos(_gait) * 0.09
			pose["head"] = -cos(_gait) * 0.05
			pose["bounce"] = (0.5 + 0.5 * sin(_gait)) * 0.030
			pose["ears"] = 0.62
			pose["tail_lift"] = -0.18
		JUMP:
			legs.assign([1.05, 0.85, -0.95, -0.75])
			pose["pitch"] = 0.30
			pose["ears"] = 0.48
			pose["head"] = -0.10
			pose["tail_lift"] = -0.05
		APEX:
			legs.assign([0.60, 0.40, -0.60, -0.40])
			pose["ears"] = -0.14
			pose["tail_lift"] = 0.20
		FALL:
			# Front paws reach for the ground and the nose dips: never mistaken
			# for the climb.
			legs.assign([1.15, 0.95, 0.35, 0.15])
			pose["pitch"] = -0.26
			pose["head"] = 0.16
			pose["ears"] = -0.34
			pose["tail_lift"] = 0.36
		TUMBLE:
			legs.assign([1.40, 1.25, -1.45, -1.30])
			pose["drop"] = -0.076
			pose["head"] = -0.10
			pose["ears"] = 0.30
			pose["tail_lift"] = -0.25
		SIT:
			# Rump on the ground with a hind paw peeking out each side, front legs
			# upright.
			legs.assign([-0.50, -0.50, -0.42, -0.42])
			pose["haunch"] = 1.0
			pose["pitch"] = 0.52
			pose["drop"] = -0.040
			pose["head"] = -0.44
			pose["tail_lift"] = -0.10
			pose["tail_wag"] = sin(_clock * 7.0) * 0.45
		_:
			pose["tail_wag"] = sin(_clock * 9.0) * 0.5
			var breath := sin(_clock * TAU * BREATH_HZ) * BREATH_SWELL
			pose["squash"] = Vector3(1.0 - breath * 0.4, 1.0 + breath, 1.0 + breath * 0.5)
	if _mood() == Parts.CALM \
			and fposmod(_clock, EYE_BLINK_EVERY) > EYE_BLINK_EVERY - EYE_BLINK_SECONDS:
		pose["eyes"] = EYE_SHUT
	_add_reaction(pose)
	if not reduced_motion and _pose in [TROT, SPRINT]:
		# Ears flop with each stride.
		pose["ears"] = float(pose["ears"]) + sin(_gait * 2.0) * 0.12
	if reduced_motion:
		pose["tail_wag"] = 0.0
		pose["head_turn"] = 0.0
		pose["bounce"] = 0.0
		pose["squash"] = Vector3.ONE
		pose["eyes"] = 1.0
	_duck(pose, _headroom(state))
	return pose


## Not decoration, so reduced motion keeps it.
func _duck(pose: Dictionary, room: float) -> void:
	if room >= EARS_UP:
		return
	pose["ears"] = lerpf(EARS_FLAT, float(pose["ears"]), inverse_lerp(EARS_DOWN, EARS_UP,
		maxf(room, EARS_DOWN)))
	var low := clampf(room / EARS_DOWN, DUCK_LOWEST, 1.0)
	pose["squash"] = (pose["squash"] as Vector3) * Vector3(2.0 - low, low, 2.0 - low)
	pose["duck"] = low


## Clear height above her paws, in her own drawn metres.
func _headroom(state: State) -> float:
	var room := INF
	var half := State.BODY_SIZE.x * 0.5
	for side: float in [-half, half - 0.001]:
		var column := floori((state.position.x + side) / Grid.TILE)
		for row: int in [0, 1]:
			var over := floori((state.position.y - State.BODY_SIZE.y) / Grid.TILE) - row
			if state.grid.is_solid(Vector2i(column, over)):
				room = minf(room, state.position.y - (over + 1) * Grid.TILE)
				break
	return room * Art.WORLD_SCALE / scale.y


func _add_reaction(pose: Dictionary) -> void:
	if _reaction_left <= 0.0:
		return
	var played: float = 1.0 - _reaction_left / float(REACTIONS[_reaction])
	var swell := sin(played * PI)
	match _reaction:
		"land":
			pose["squash"] = Vector3(1.0 + 0.14 * swell, 1.0 - 0.16 * swell, 1.0 + 0.1 * swell)
		"stomp":
			pose["squash"] = Vector3(1.0 - 0.1 * swell, 1.0 + 0.16 * swell, 1.0 - 0.06 * swell)
		"eat":
			pose["head"] = float(pose["head"]) - 0.4 * swell
		"hurt":
			pose["ears"] = 1.0
			pose["head_turn"] = sin(played * TAU * 4.0) * 0.3 * (1.0 - played)


func _apply(pose: Dictionary, delta: float) -> void:
	var weight := 1.0 if _snap or delta <= 0.0 else 1.0 - exp(-SETTLE_RATE * delta)
	_snap = false
	var legs: Array[float] = pose["legs"]
	for index in 4:
		_legs[index].rotation.z = lerpf(_legs[index].rotation.z, legs[index], weight)
		if index >= 2:
			var tuck := HAUNCH_TUCK * Vector3(1, 1, signf(LEG_PIVOTS[index].z)) * float(pose["haunch"])
			_legs[index].position = _legs[index].position.lerp(LEG_PIVOTS[index] + tuck, weight)
	_torso.rotation.z = lerpf(_torso.rotation.z, pose["pitch"], weight)
	# A bigger body stands that much higher, so its paws stay on the ground.
	var stand := TORSO_PIVOT.y * (FULL_BODY.y if pose["full"] else 1.0)
	_torso.position.y = lerpf(_torso.position.y,
		stand + float(pose["drop"]) + float(pose["bounce"]), weight)
	_head.rotation.z = lerpf(_head.rotation.z, pose["head"], weight)
	# Toward the player's side, whichever way she runs.
	_head.rotation.y = float(pose["head_turn"]) - HEAD_OPEN * cos(_yaw) / cos(BODY_OPEN)
	_eyes.scale.y = pose["eyes"]
	for index in _ears.size():
		var splay := EAR_SPLAY if index == 0 else -EAR_SPLAY
		# There is no time to settle on the way into a ceiling.
		_ears[index].rotation = Vector3(splay, 0.0,
			lerpf(_ears[index].rotation.z, pose["ears"], weight if pose["duck"] == 1.0 else 1.0))
	_tail.rotation = Vector3(0.0, pose["tail_wag"],
		lerpf(_tail.rotation.z, pose["tail_lift"], weight))
	_rig.scale = pose["squash"]
	_belly.scale = _belly.scale.lerp(FULL_BELLY if pose["full"] else Vector3.ONE, weight)
	_torso.scale = _torso.scale.lerp(FULL_BODY if pose["full"] else Vector3.ONE, weight)


func _present_blink(state: State) -> void:
	var alpha := 1.0
	if state.is_invulnerable() and not state.over:
		var wave := 0.5 + 0.5 * cos(TAU * BLINK_HZ * state.invulnerable_left)
		alpha = lerpf(BLINK_LOWEST, 1.0, wave)
	_finish.shader = FADING_INK if alpha < 1.0 else Detail.INK_SHADER
	_finish.set_shader_parameter("opacity", alpha)


## Lies her along whatever she stands on, and turns the last heart into a cute
## topple, never a death animation. Reduced motion skips the somersault and just
## finds her flopped on her tummy.
func _present_footing(state: State) -> void:
	_rig.position = Vector3.ZERO
	_rig.rotation.z = 0.0
	if state.grounded and state.grid.slope_count > 0:
		var left := _ground_y(state, state.position.x - State.BODY_SIZE.x * 0.5)
		var right := _ground_y(state, state.position.x + State.BODY_SIZE.x * 0.5 - 0.001)
		if is_finite(left) and is_finite(right):
			_rig.position.y = (state.position.y - (left + right) * 0.5) * Art.WORLD_SCALE / scale.y
			_rig.rotation.z = atan2(left - right, State.BODY_SIZE.x) * state.facing
	elif state.over and not state.grounded:
		var ground := _ground_y(state, state.position.x)
		if is_finite(ground):
			var length := State.CLEAR_SECONDS if state.cleared else State.TUMBLE_SECONDS
			_rig.position.y = (state.position.y - ground) * Art.WORLD_SCALE / scale.y \
				* smoothstep(0.0, COME_DOWN_SECONDS, length - state.tumble_left)
	if _pose != TUMBLE or reduced_motion:
		return
	var played := clampf((1.0 - state.tumble_left / State.TUMBLE_SECONDS) / TUMBLE_SPIN, 0.0, 1.0)
	var turn := TAU * ease(played, 0.6)
	# About her middle, not her paws, or half the somersault would be underground.
	_rig.position += TUMBLE_ABOUT - Basis(Vector3.BACK, turn) * TUMBLE_ABOUT
	_rig.position.y += sin(played * PI) * TUMBLE_HOP
	_rig.rotation.z += turn


## Contact alignment is essential pose, not decorative motion: reduced motion
## keeps it, and neither the pitch nor the visual offset changes the body.
static func _ground_y(state: State, x: float) -> float:
	var column := floori(x / Grid.TILE)
	for row in range(floori((state.position.y - 0.001) / Grid.TILE), state.grid.bottom_row + 1):
		var surface := state.grid.surface_y(Vector2i(column, row), x)
		if is_finite(surface) and surface >= state.position.y - 0.002:
			return surface
	return INF


# --------------------------------------------------------------------------
# Parts
# --------------------------------------------------------------------------


func _pivot(parent: Node3D, pivot_name: String, at: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = pivot_name
	pivot.position = at
	parent.add_child(pivot)
	return pivot


func _part(parent: Node3D, part: String) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	body.name = part.to_pascal_case() + "Mesh"
	body.mesh = Parts.mesh_for(part)
	body.material_override = _finish
	parent.add_child(body)
	return body
