extends RefCounted

## Dolce's sculpt: one smooth, vertex-painted mesh per pivot of her rig
## (DESIGN §7.2). `dolce_model.gd` poses these; nothing here moves.
##
## She is a chihuahua-pug mix drawn as a plush toy (owner decision): a big round
## head with large dark eyes and a short muzzle, ears that stand up and fold
## over at the tips, a round body on stubby legs and a pug's curled tail. Each
## part is skinned once from blended clay (`MeshBuilder.sculpt`) or a tapered
## limb (`MeshBuilder.tube`) and shared by every Dolce on screen. Her coat is
## painted by position with soft edges, all in `dolce_art.gd`'s colours.
##
## Her eyes, blush and mouth are laid on the clay of her face instead of being
## pushed into it, so nothing bulges; what she wears is fitted to `TORSO` the
## same way.
##
## All measurements are metres from the part's own pivot, nose toward +x.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")

## Her expressions, as suffixes of the "head" and "eyes" parts.
const CALM := ""
const HAPPY := "_happy"
const ALERT := "_alert"
const MOODS: Array[String] = [CALM, HAPPY, ALERT]

## The clay of her body: chest, tummy, rump and the root of her neck.
const TORSO := [
	[Vector3(0.062, 0.000, 0), Vector3(0.078, 0.080, 0.078)],
	[Vector3(-0.015, -0.004, 0), Vector3(0.105, 0.077, 0.079)],
	[Vector3(-0.092, -0.002, 0), Vector3(0.070, 0.075, 0.075)],
	[Vector3(0.088, 0.058, 0), Vector3(0.056, 0.060, 0.057)],
]
const TORSO_MELT := 0.05
## The socket at the root of her neck that everything worn on her body hangs from.
const COLLAR_AT := Vector3(0.080, 0.052, 0.0)
## The clay of her head: an apple dome, plump cheeks and a short, wide muzzle.
const HEAD := [
	[Vector3(0.028, 0.082, 0), Vector3(0.100, 0.096, 0.104)],
	[Vector3(0.062, 0.044, 0.050), Vector3(0.054, 0.046, 0.052)],
	[Vector3(0.116, 0.038, 0.016), Vector3(0.041, 0.029, 0.029)],
	[Vector3(0.108, 0.020, 0), Vector3(0.034, 0.020, 0.028)],
]
const HEAD_MELT := 0.034
const HEAD_CORE := Vector3(0.050, 0.062, 0)

## Her eyes sit wide and low on the face; a blink closes them toward this line.
const EYE_LINE := Vector3(0.100, 0.074, 0.0)
const EYE_AT := Vector3(0.108, 0.074, 0.058)
const EYE_SIZE := Vector2(0.0245, 0.0310)
const EYE_DOME := 0.0050
## Under her nose, where her mouth is drawn.
const MOUTH_AT := Vector3(0.156, 0.032, 0.0)
const NOSE_AT := Vector3(0.150, 0.058, 0.0)

## An ear is a tall leaf: how far along it, and how wide it is there on each
## side of its spine. The fold bends it forward until the tip hangs down.
const EAR_LENGTH := 0.156
const EAR_OUTLINE: Array[Vector2] = [
	Vector2(-0.10, 0.022), Vector2(0.0, 0.035), Vector2(0.14, 0.045), Vector2(0.30, 0.0500),
	Vector2(0.46, 0.0490), Vector2(0.60, 0.044), Vector2(0.72, 0.037), Vector2(0.84, 0.027),
	Vector2(0.94, 0.015), Vector2(1.0, 0.0),
]
const EAR_FOLD := Vector2(0.52, 0.70)
const EAR_FOLD_TURN := 2.45
const EAR_ROWS := 24
const EAR_SEGMENTS := 18

static var _meshes: Dictionary[String, ArrayMesh] = {}
## Sculpted once and shared by every expression.
static var _skull: MeshBuilder


## Each part's mesh, built once and shared by every Dolce on screen.
static func mesh_for(part: String) -> ArrayMesh:
	if not _meshes.has(part):
		var mesh := MeshBuilder.new()
		match part:
			"torso":
				mesh.sculpt(Vector3.ZERO, TORSO, TORSO_MELT, _torso_coat, 44, 34)
			"belly":
				_belly(mesh)
			"leg_front":
				_front_leg(mesh)
			"leg_back":
				_back_leg(mesh)
			"head", "head_happy", "head_alert":
				_head(mesh, part.trim_prefix("head"))
			"eyes", "eyes_happy", "eyes_alert":
				_eyes(mesh, part.trim_prefix("eyes"))
			"ear_near":
				_ear(mesh, 1.0)
			"ear_far":
				_ear(mesh, -1.0)
			"tail":
				_tail(mesh)
		_meshes[part] = mesh.finish()
	return _meshes[part]


## Where her body's surface lies along `out` from `core`, both in the torso
## pivot's space: how a harness or a collar is cut to fit her.
static func on_torso(core: Vector3, out: Vector3) -> Vector3:
	return MeshBuilder.clay_point(core, out, TORSO, TORSO_MELT)


# --------------------------------------------------------------------------
# Body
# --------------------------------------------------------------------------


static func _torso_coat(point: Vector3) -> Color:
	var saddle := smoothstep(0.030, 0.074, point.y) * smoothstep(0.10, 0.02, point.x)
	var bib := smoothstep(0.066, 0.108, point.x) * smoothstep(0.062, 0.020, point.y)
	var tummy := smoothstep(-0.040, -0.062, point.y)
	return Art.FAWN.lerp(Art.FAWN_DARK, saddle * 0.55) \
		.lerp(_shaded_cream(0.45), bib).lerp(_shaded_cream(0.85), tummy)


## Ink shades cream toward grey, so wherever she is usually in her own shade
## (under her chin, down her chest) the cream is painted warmer to begin with.
static func _shaded_cream(warmth: float) -> Color:
	return Art.MARKINGS.lerp(Art.CHIN, warmth)


## Hidden inside her until she is Full, when the pivot swells it into a round tum.
static func _belly(mesh: MeshBuilder) -> void:
	mesh.ellipsoid(Vector3(-0.022, -0.012, 0), Vector3(0.176, 0.096, 0.112), Art.FAWN, 28)
	mesh.repaint(0, func(point: Vector3, _color: Color) -> Color:
		return Art.FAWN.lerp(_shaded_cream(0.85), smoothstep(-0.010, -0.032, point.y)))


## Stubby and straight, with a cream sock.
static func _front_leg(mesh: MeshBuilder) -> void:
	mesh.tube(PackedVector3Array([
		Vector3(-0.004, 0.018, 0), Vector3(-0.002, -0.020, 0), Vector3(0.000, -0.056, 0),
		Vector3(0.002, -0.084, 0),
	]), PackedVector2Array([
		Vector2(0.036, 0.028), Vector2(0.032, 0.028), Vector2(0.0275, 0.0265), Vector2(0.0265, 0.0265),
	]), PackedColorArray([
		Art.FAWN, Art.FAWN, Art.FAWN.lerp(Art.MARKINGS, 0.55), Art.MARKINGS,
	]), 16)
	_paw(mesh, 0.012)


## A round drumstick of a thigh over the same little sock.
static func _back_leg(mesh: MeshBuilder) -> void:
	mesh.tube(PackedVector3Array([
		Vector3(0.000, 0.016, 0), Vector3(0.004, -0.018, 0), Vector3(-0.002, -0.052, 0),
		Vector3(-0.004, -0.084, 0),
	]), PackedVector2Array([
		Vector2(0.048, 0.030), Vector2(0.049, 0.034), Vector2(0.034, 0.029), Vector2(0.0265, 0.0265),
	]), PackedColorArray([
		Art.FAWN, Art.FAWN, Art.FAWN.lerp(Art.MARKINGS, 0.35), Art.MARKINGS,
	]), 16)
	_paw(mesh, 0.008)


## A round mitten with its toes stitched on, its sole on the ground.
static func _paw(mesh: MeshBuilder, forward: float) -> void:
	mesh.ellipsoid(Vector3(forward, -0.0925, 0), Vector3(0.068, 0.036, 0.058), Art.MARKINGS, 18)
	for toe: float in [-1.0, 1.0]:
		mesh.cord(PackedVector3Array([
			Vector3(forward + 0.0245, -0.0800, 0.0095 * toe),
			Vector3(forward + 0.0315, -0.0870, 0.0100 * toe),
			Vector3(forward + 0.0338, -0.0960, 0.0095 * toe),
		]), PackedFloat32Array([0.0010, 0.0018, 0.0012]), Art.STITCH, 5)


# --------------------------------------------------------------------------
# Head
# --------------------------------------------------------------------------


static func _head(mesh: MeshBuilder, mood: String) -> void:
	if _skull == null:
		_skull = MeshBuilder.new()
		_skull.sculpt(HEAD_CORE, HEAD, HEAD_MELT, _head_coat, 48, 40)
		# A pug's nose: wide, flat and shiny, high on a short muzzle.
		_skull.sculpt(NOSE_AT, [
			[NOSE_AT, Vector3(0.0150, 0.0115, 0.0120)],
			[NOSE_AT + Vector3(-0.002, 0.0025, 0.0085), Vector3(0.0120, 0.0100, 0.0110)],
		], 0.008, func(_point: Vector3) -> Color: return Art.NOSE, 18, 12)
		var shine := MeshBuilder.new()
		shine.stud(Vector3.ZERO, Vector3(0.0105, 0.0060, 0.0030), Art.NOSE.lerp(Color.WHITE, 0.62), 12)
		var up := Vector3(0.62, 0.78, 0.0).normalized()
		var from := _skull.mark()
		_skull.stamp(shine, Transform3D(Basis(Vector3.FORWARD, Vector3.FORWARD.cross(-up), up),
			NOSE_AT + up * 0.0128 + Vector3(0, 0, 0.0045)))
		_skull.flatten(from, up)
	mesh.stamp(_skull, Transform3D.IDENTITY)
	for side: float in [1.0, -1.0]:
		var cheek := _frame(Vector3(0.082, 0.034, 0.092 * side))
		_stain(mesh, cheek, Vector2.ZERO, Vector2(0.024, 0.0165), Art.BLUSH)
		# Eyebrow spots, the marking that makes a small dog look worried or wise.
		var brow := _frame(Vector3(0.098, 0.126, 0.040 * side))
		var raised := {HAPPY: 0.004, ALERT: 0.010}.get(mood, 0.0) as float
		_stain(mesh, brow, Vector2(0.0, raised), Vector2(0.0150, 0.0092), Art.MARKINGS,
			0.35 * side * (-1.0 if mood == ALERT else 1.0))
	_mouth(mesh, mood)


## The coat of her head: a cream muzzle that runs up between her eyes in a thin
## blaze, and under her chin. No mask.
static func _head_coat(point: Vector3) -> Color:
	var across := absf(point.z)
	var snout := ((point - Vector3(0.122, 0.026, 0.0)) / Vector3(0.054, 0.046, 0.066)).length()
	var muzzle := smoothstep(1.16, 0.92, snout)
	var throat := smoothstep(0.022, 0.002, point.y) * smoothstep(0.02, 0.07, point.x)
	var blaze := smoothstep(0.019, 0.008, across - 0.05 * maxf(0.095 - point.y, 0.0)) \
		* smoothstep(0.05, 0.09, point.x) * smoothstep(0.172, 0.140, point.y)
	var crown := smoothstep(0.110, 0.175, point.y) * smoothstep(0.10, 0.02, point.x) * 0.45
	var cream := _shaded_cream(smoothstep(0.040, 0.014, point.y))
	return Art.FAWN.lerp(Art.FAWN_DARK, crown).lerp(cream, maxf(muzzle, maxf(throat, blaze)))


## A little curl under her nose. Pleased, it drops open round her tongue;
## alarmed, it is a small round "oh".
static func _mouth(mesh: MeshBuilder, mood: String) -> void:
	var under := _frame(MOUTH_AT)
	if mood == ALERT:
		_line(mesh, under, [Vector2(0, 0.014), Vector2(0, 0.004)], 0.0017)
		_dome(mesh, under, Vector2(0, -0.0065), Vector2(0.0080, 0.0095), 0.0022, Art.MOUTH)
		return
	if mood == HAPPY:
		var open := mesh.mark()
		_print(mesh, under, Vector2(0, -0.0105), Vector2(0.0205, 0.0170), 0.0010, Art.MOUTH)
		_print(mesh, under, Vector2(0, -0.0185), Vector2(0.0140, 0.0095), 0.0020, Art.TONGUE)
		mesh.flatten(open, under.basis.z + Vector3.UP * 0.8)
	var lift := 0.0050 if mood == HAPPY else 0.0
	var dip := 0.0045 if mood == HAPPY else 0.0
	_line(mesh, under, [Vector2(0, 0.014), Vector2(0, 0.001 + dip)], 0.0017)
	for side: float in [1.0, -1.0]:
		_line(mesh, under, [
			Vector2(0, 0.001 + dip), Vector2(0.0055 * side, -0.0055 + dip),
			Vector2(0.0135 * side, -0.0070 + dip), Vector2(0.0220 * side, -0.0035 + lift * 0.8),
			Vector2(0.0290 * side, 0.0035 + lift),
		], 0.0020)
	if mood == CALM:
		# The tip of her tongue, forgotten.
		var tip := under * Vector3(0, -0.0115, 0.0010)
		mesh.ellipsoid(tip, Vector3(0.0090, 0.0165, 0.0145), Art.TONGUE, 14)


# --------------------------------------------------------------------------
# Eyes
# --------------------------------------------------------------------------


## Large, dark and set into her face. Alarm opens them a little wider round a
## smaller pupil, which shows more of the brown and never a staring white.
static func _eyes(mesh: MeshBuilder, mood: String) -> void:
	var gaze := MeshBuilder.new()
	for side: float in [1.0, -1.0]:
		var eye := _frame(EYE_AT * Vector3(1, 1, side))
		if mood == HAPPY:
			_smiling_eye(gaze, eye, side)
			continue
		var wide := mood == ALERT
		var size := EYE_SIZE * (1.10 if wide else 1.0)
		_dome(gaze, eye, Vector2.ZERO, size, EYE_DOME, Art.EYE)
		var graphic := gaze.mark()
		_print(gaze, eye, Vector2(0, -0.0042), size * Vector2(0.78, 0.76), 0.0009, Art.IRIS, size)
		var pupil := Vector2(0.46, 0.46) if wide else Vector2(0.62, 0.60)
		_print(gaze, eye, Vector2(0, 0.0004), size * pupil, 0.0017, Art.EYE, size)
		# Both lights on the same side of the screen, as one window would leave.
		_print(gaze, eye, Vector2(-0.0066, 0.0118), Vector2(0.0082, 0.0092), 0.0025, Color.WHITE, size)
		_print(gaze, eye, Vector2(0.0074, -0.0108), Vector2(0.0040, 0.0044), 0.0022, Art.CREAM, size)
		gaze.flatten(graphic, eye.basis.z + Vector3.UP * 1.3)
		_lashes(gaze, eye, side, size)
	mesh.stamp(gaze, Transform3D(Basis.IDENTITY, -EYE_LINE))


## Two flicks at each outer corner.
static func _lashes(mesh: MeshBuilder, eye: Transform3D, side: float, size: Vector2) -> void:
	for lash: Array in [[0.42, 0.0125], [0.92, 0.0105]]:
		var angle: float = lash[0]
		var root := Vector2(-side * cos(angle) * size.x, sin(angle) * size.y) * 0.96
		var tip := root + Vector2(-side * cos(angle * 0.8), sin(angle * 0.8 + 0.2)) * float(lash[1])
		var start := _on_head(eye * Vector3(root.x, root.y, 0)) + eye.basis.z * 0.0030
		var end := _on_head(eye * Vector3(tip.x, tip.y, 0)) + eye.basis.z * 0.0060
		mesh.cord(PackedVector3Array([start, start.lerp(end, 0.5) + Vector3(0, -0.0012, 0), end]),
			PackedFloat32Array([0.0026, 0.0020, 0.0007]), Art.EYE)


## Squeezed shut with pleasure: one dark arch, lashes and all.
static func _smiling_eye(mesh: MeshBuilder, eye: Transform3D, side: float) -> void:
	var arch := PackedVector3Array()
	var width := PackedFloat32Array()
	for step in 11:
		var angle := PI * step / 10.0
		arch.append(_on_head(eye * Vector3(cos(angle) * 0.0240, -0.0070 + sin(angle) * 0.0190, 0))
			+ eye.basis.z * 0.0020)
		width.append(lerpf(0.0022, 0.0046, sin(angle)))
	mesh.cord(arch, width, Art.EYE, 8)
	for lash: Vector2 in [Vector2(-0.0240, -0.0060), Vector2(-0.0205, 0.0040)]:
		var start := _on_head(eye * Vector3(lash.x * side, lash.y, 0)) + eye.basis.z * 0.0020
		var end := _on_head(eye * Vector3(lash.x * side * 1.42, lash.y + 0.0030, 0)) + eye.basis.z * 0.0045
		mesh.cord(PackedVector3Array([start, end]), PackedFloat32Array([0.0024, 0.0008]), Art.EYE)


# --------------------------------------------------------------------------
# Drawing on her face
# --------------------------------------------------------------------------


static func _on_head(aim: Vector3) -> Vector3:
	return MeshBuilder.clay_point(HEAD_CORE, aim - HEAD_CORE, HEAD, HEAD_MELT)


## A drawing board laid on her head under `aim`: x to the right as you look at
## it, y up her face and z straight off it.
static func _frame(aim: Vector3) -> Transform3D:
	const NEAR := 0.012
	var out := (aim - HEAD_CORE).normalized()
	var right := Vector3.UP.cross(out).normalized()
	var up := out.cross(right)
	var at := _on_head(aim)
	var across := _on_head(at + right * NEAR) - _on_head(at - right * NEAR)
	var rise := _on_head(at + up * NEAR) - _on_head(at - up * NEAR)
	var off := across.cross(rise).normalized()
	right = Vector3.UP.cross(off).normalized()
	return Transform3D(Basis(right, off.cross(right), off), at)


## A smooth, solid oval at `spot` on `board`, `half` as wide and tall: `lift`
## proud of her face in the middle and tucked under it at the rim.
static func _dome(
	mesh: MeshBuilder, board: Transform3D, spot: Vector2, half: Vector2, lift: float, color: Color
) -> void:
	_oval(mesh, board, spot, half, 0.0,
		func(out: float, _at: Vector2) -> float:
			return lift * (1.0 - pow(out, 4.0)) - 0.0008 * pow(out, 4.0),
		func(_out: float, _at: Vector3) -> Color: return color)


## The same oval printed flat, `lift` off her face, or off the dome of an eye of
## the size `eye`.
static func _print(
	mesh: MeshBuilder, board: Transform3D, spot: Vector2, half: Vector2, lift: float, color: Color,
	eye := Vector2.ZERO
) -> void:
	_oval(mesh, board, spot, half, 0.0,
		func(_out: float, at: Vector2) -> float:
			if eye.is_zero_approx():
				return lift
			return lift + EYE_DOME * (1.0 - pow(minf((at / eye).length(), 1.0), 4.0)),
		func(_out: float, _at: Vector3) -> Color: return color)


## A tint in her coat, fading out into it: blush, and the spots over her eyes.
static func _stain(
	mesh: MeshBuilder, board: Transform3D, spot: Vector2, half: Vector2, color: Color, turn := 0.0
) -> void:
	_oval(mesh, board, spot, half, turn,
		func(_out: float, _at: Vector2) -> float: return 0.0005,
		func(out: float, at: Vector3) -> Color:
			return color.lerp(_head_coat(at), smoothstep(0.35, 0.95, out)))


## Rings of points laid on her head: `rise` says how far each stands off it, from
## how far out it is (0 to 1) and where on the board, and `paint` its colour.
static func _oval(
	mesh: MeshBuilder, board: Transform3D, spot: Vector2, half: Vector2, turn: float,
	rise: Callable, paint: Callable
) -> void:
	const RINGS := 4
	var segments := 22 if half.x > 0.012 else 12
	var rows: Array[PackedVector3Array] = []
	var tones: Array[PackedColorArray] = []
	for ring in RINGS + 1:
		var out := float(ring) / RINGS
		var row := PackedVector3Array()
		var tone := PackedColorArray()
		for segment in segments:
			# The middle is one point: there is no need to look for it over and over.
			if ring == 0 and segment > 0:
				row.append(row[0])
				tone.append(tone[0])
				continue
			var angle := TAU * segment / segments
			var at := spot + (Vector2(cos(angle) * half.x, sin(angle) * half.y) * out).rotated(turn)
			var point := _on_head(board * Vector3(at.x, at.y, 0)) \
				+ board.basis.z * float(rise.call(out, at))
			row.append(point)
			tone.append(paint.call(out, point))
		rows.append(row)
		tones.append(tone)
	mesh.skin(rows, tones, board.basis.z)


## An ink line drawn on `board` through `spots`, thinner at its ends.
static func _line(mesh: MeshBuilder, board: Transform3D, spots: Array, width: float) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for index in spots.size():
		var spot: Vector2 = spots[index]
		path.append(_on_head(board * Vector3(spot.x, spot.y, 0)) + board.basis.z * 0.0004)
		radii.append(width * (0.62 if index == 0 or index == spots.size() - 1 else 1.0))
	mesh.cord(path, radii, Art.MOUTH)


# --------------------------------------------------------------------------
# Ears and tail
# --------------------------------------------------------------------------


## A cupped leaf that stands up, opens forward and a little outward, and folds
## over at the top: pink inside, with the darker back of the tip hanging down in
## front.
static func _ear(mesh: MeshBuilder, side: float) -> void:
	var opening := Vector3(0.96, 0.0, 0.28 * side)
	var across := opening.cross(Vector3.UP)
	var rows: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	var first := EAR_OUTLINE[0].x
	var spine := Vector3(0, EAR_LENGTH * first, 0)
	var before := first
	for step in EAR_ROWS + 1:
		var along := lerpf(first, 1.0, float(step) / EAR_ROWS)
		var bend := -0.10 + (EAR_FOLD_TURN + 0.10) * smoothstep(EAR_FOLD.x, EAR_FOLD.y, along)
		var up := Vector3.UP * cos(bend) + opening * sin(bend)
		var front := opening * cos(bend) - Vector3.UP * sin(bend)
		spine += up * (along - before) * EAR_LENGTH
		before = along
		var width := _ear_width(along)
		# Deeply cupped at the root, and flat by the time it folds.
		var cup := 0.44 * width * smoothstep(0.80, 0.30, along)
		var thick := lerpf(0.0150, 0.0085, along) * minf(1.0, width / 0.014)
		var row := PackedVector3Array()
		var tone := PackedColorArray()
		for segment in EAR_SEGMENTS:
			var angle := TAU * segment / EAR_SEGMENTS
			var lift := sin(angle)
			var depth := -cup * absf(lift) + (0.0 if lift > 0.0 else lift * thick)
			row.append(spine + across * cos(angle) * width + front * depth)
			var pink := smoothstep(0.22, 0.52, lift)
			var tip := smoothstep(0.42, 0.72, along)
			tone.append(Art.FAWN.lerp(Art.FAWN_DARK, tip * 0.95).lerp(Art.EAR_INSIDE, pink))
		rows.append(row)
		colors.append(tone)
	mesh.skin(rows, colors)


static func _ear_width(along: float) -> float:
	for index in range(1, EAR_OUTLINE.size()):
		var from := EAR_OUTLINE[index - 1]
		var to := EAR_OUTLINE[index]
		if along <= to.x:
			return lerpf(from.y, to.y, (along - from.x) / (to.x - from.x))
	return 0.0


## A pug's cinnamon bun: up off her rump and round on itself, with a cream tip.
static func _tail(mesh: MeshBuilder) -> void:
	const TURNS := 1.22
	const JOINTS := 11
	var path := PackedVector3Array([Vector3(0.026, -0.018, 0)])
	var girth := PackedVector2Array([Vector2(0.020, 0.020)])
	var coat := PackedColorArray([Art.FAWN])
	for joint in JOINTS:
		var along := float(joint) / (JOINTS - 1)
		var angle := -1.25 - TAU * TURNS * along
		var radius := lerpf(0.044, 0.011, pow(along, 0.85))
		path.append(Vector3(-0.010 + cos(angle) * radius, 0.046 + sin(angle) * radius, 0.010 * along))
		girth.append(Vector2.ONE * lerpf(0.0215, 0.0130, along))
		coat.append(Art.FAWN.lerp(Art.FAWN_DARK, 0.6 * sin(along * PI)).lerp(Art.MARKINGS,
			smoothstep(0.62, 0.80, along)))
	mesh.tube(path, girth, coat, 14, 2)
