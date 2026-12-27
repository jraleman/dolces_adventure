extends RefCounted

## A small lit set for portraits: the store card, the setup plinth, the gallery
## turntable and the share card all stand Dolce, or an exhibit, in one.
##
## Adapted from Cube Trials' store preview: a `SubViewport` under the card, the
## run's own daylight (so a colour is judged in the light it is worn in), and
## a camera that fits the subject's measured outline at whatever size the card
## is. Measured rather than dialled in, because a hat or a cape changes it.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const Daylight = preload("res://games/dolces_adventure/world/daylight.gd")

## Enough points per surface that a smooth shape's edge is within a millimetre.
const OUTLINE_POINTS := 240
const OUTLINE := &"portrait_outline"


## Builds the set inside `host`: `{viewport, stage, camera, daylight}`. A clear
## background cuts the subject out against the menu behind it; otherwise the
## Backyard's sky shows.
static func build(host: Control, clear_background := true, msaa := Viewport.MSAA_2X) -> Dictionary:
	var container := SubViewportContainer.new()
	container.name = "Case"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.name = "Portrait"
	viewport.transparent_bg = clear_background
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	viewport.msaa_3d = msaa
	# The viewport goes in first: a stretching container sizes its viewport as
	# it is laid out, and one added afterwards would keep the 512px default
	# and be cropped by a smaller card.
	container.add_child(viewport)
	host.add_child(container)
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Node3D.new()
	stage.name = "Studio"
	viewport.add_child(stage)
	var daylight := Daylight.new(stage)
	if clear_background:
		daylight.environment.background_mode = Environment.BG_CLEAR_COLOR
	# Nothing here stands on lit ground, so shadows would only cost.
	daylight.set_shadows(false)
	var camera := Camera3D.new()
	camera.name = "Lens"
	camera.near = 0.02
	camera.far = 60.0
	camera.current = true
	stage.add_child(camera)
	return {"viewport": viewport, "stage": stage, "camera": camera, "daylight": daylight}


## The points that decide how big the subject looks, in the stage's space: a
## sample of every visible mesh's own vertices. Not their boxes, because the box
## around a turned head is half as big again as the head, and a portrait framed
## on boxes leaves her small in her own card.
static func outline(stage: Node3D, subject: Node3D) -> PackedVector3Array:
	var to_stage := stage.global_transform.affine_inverse()
	var points := PackedVector3Array()
	var parts: Array = subject.find_children("*", "MeshInstance3D", true, false)
	if subject is MeshInstance3D:
		parts.append(subject)
	for part: MeshInstance3D in parts:
		if part.mesh != null and part.is_visible_in_tree():
			points.append_array((to_stage * part.global_transform) * _sample(part.mesh))
	return points


## Read back once per mesh and kept with it: a shelf of cards shares her parts.
static func _sample(mesh: Mesh) -> PackedVector3Array:
	if mesh.has_meta(OUTLINE):
		return mesh.get_meta(OUTLINE)
	var points := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		var step := maxi(1, vertices.size() / OUTLINE_POINTS)
		for index in range(0, vertices.size(), step):
			points.append(vertices[index])
	mesh.set_meta(OUTLINE, points)
	return points


## Stands `camera` along `lens` as close as it can be with every point still in
## the frame and `margin` to spare, for a frame of `aspect` (width / height),
## and centres what it sees rather than the box it came in.
static func frame(
	camera: Camera3D, points: PackedVector3Array, lens: Vector3, field_of_view: float,
	aspect: float, margin := 1.08
) -> void:
	if points.is_empty() or aspect <= 0.0:
		return
	var view := Basis.looking_at(-lens)
	var half_height := tan(deg_to_rad(field_of_view) * 0.5) / margin
	var half_width := half_height * aspect
	# A point's reach past each edge of a frame whose lens is at the origin.
	# The two sides of an axis settle where the lens stands on it, and together
	# how far back it has to be.
	var right := -INF
	var left := -INF
	var top := -INF
	var bottom := -INF
	for point in Transform3D(view.inverse(), Vector3.ZERO) * points:
		var wide := point.z * half_width
		var tall := point.z * half_height
		right = maxf(right, point.x + wide)
		left = maxf(left, wide - point.x)
		top = maxf(top, point.y + tall)
		bottom = maxf(bottom, tall - point.y)
	var back := maxf((right + left) / (2.0 * half_width), (top + bottom) / (2.0 * half_height))
	camera.fov = field_of_view
	camera.transform = Transform3D(
		view, view * Vector3((right - left) * 0.5, (top - bottom) * 0.5, back)
	)
