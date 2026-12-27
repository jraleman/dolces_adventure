extends RefCounted

## A sun and sky rig the run advances on model time, never wall-clock time.
##
## Copied from Cube Trials' `world/daylight.gd` and adapted: a biome palette
## dictionary replaces that game's course scenery enum, and a new biome's
## palette blends in over `BLEND_SECONDS` (instantly under reduced motion).
## A palette may scale the sun and ambient light, and set `night`, which is how
## the Night Market is night whatever the clock says.
##
## Compatibility draws a shadow-casting sun in a second pass and adds it after
## the picture is already in sRGB, which reads far brighter than the same sun
## without shadows. The run casts shadows and the portraits do not, so
## `set_shadows()` also picks the energies that make the two agree.

const CYCLE_SECONDS := 240.0
const START_PHASE := 0.34
const BLEND_SECONDS := 1.5
## Sun, sky-fill and ambient energies, without and with a shadow pass.
const PORTRAIT_LIGHT := Vector3(0.92, 0.22, 0.50)
const RUN_LIGHT := Vector3(0.27, 0.10, 0.44)
## The lights below that only fall on Dolce, pests and food (render layer 2),
## so the things that matter lift off the scenery at dusk.
const HERO_LAYER := 2
const COLOR_KEYS: Array[String] = ["top", "horizon", "ground", "ambient", "sun", "fill"]
## Sunny back garden: the palette before any biome sets one. The sky's lower
## half shows between backdrop props, so "ground" is a hazy distant lawn.
const BACKYARD := {
	"top": Color("6fa6c9"), "horizon": Color("f3e2bf"), "ground": Color("a9c38f"),
	"ambient": Color("c4d2c4"), "sun": Color("ffe9c4"), "fill": Color("bcd9e6"),
}

var environment: Environment
var sky_material: ProceduralSkyMaterial
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var hero: DirectionalLight3D
## How dark the scene is, from the clock or from a palette that is always night.
var darkness := 0.0
var glow_color := Color.WHITE
var _light := RUN_LIGHT
var phase := START_PHASE
var _last_seconds := -1.0
var _palette: Dictionary = BACKYARD
var _from: Dictionary = BACKYARD
var _to: Dictionary = BACKYARD
var _blend := 1.0


func _init(parent: Node3D, palette: Dictionary = BACKYARD) -> void:
	_palette = palette
	_from = palette
	_to = palette
	var world_environment := WorldEnvironment.new()
	world_environment.name = "Daylight"
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var sky := Sky.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sun_angle_max = 7.0
	sky.sky_material = sky_material
	environment.sky = sky
	world_environment.environment = environment
	parent.add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	# From ahead of her and the camera's side: she always runs right, so this
	# lights her face and leaves the shade behind her.
	sun.rotation_degrees = Vector3(-42, 34, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.6
	parent.add_child(sun)
	fill = DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(-28, -128, 0)
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(fill)
	hero = DirectionalLight3D.new()
	hero.name = "HeroLight"
	hero.rotation_degrees = Vector3(-30, 18, 0)
	hero.light_cull_mask = HERO_LAYER
	hero.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(hero)
	set_elapsed(0.0)


## Real shadows for the run; none, and the light to match, for a portrait.
func set_shadows(enabled: bool) -> void:
	sun.shadow_enabled = enabled
	_light = RUN_LIGHT if enabled else PORTRAIT_LIGHT
	_refresh()


## Moves toward `palette`, over `BLEND_SECONDS` unless `instant`.
func set_palette(palette: Dictionary, instant := false) -> void:
	if palette == _to:
		return
	_from = _palette
	_to = palette
	_blend = 1.0 if instant else 0.0
	_refresh()


## Advances a palette blend; a no-op once it has finished.
func advance(delta: float) -> void:
	if _blend >= 1.0:
		return
	_blend = minf(1.0, _blend + delta / BLEND_SECONDS)
	_refresh()


func _refresh() -> void:
	var mixed := {}
	for key in COLOR_KEYS:
		mixed[key] = (_from[key] as Color).lerp(_to[key], _blend)
	for key: String in ["sun_energy", "ambient_energy"]:
		mixed[key] = lerpf(float(_from.get(key, 1.0)), float(_to.get(key, 1.0)), _blend)
	mixed["night"] = lerpf(float(_from.get("night", 0.0)), float(_to.get("night", 0.0)), _blend)
	_palette = mixed
	var seconds := _last_seconds
	_last_seconds = -1.0
	set_elapsed(maxf(seconds, 0.0))


## Zero is the biome's afternoon; the day/night toggle and reduced motion hold it.
func set_elapsed(seconds: float) -> void:
	if not is_finite(seconds) or seconds < 0.0:
		push_error("Daylight requires a finite, nonnegative time.")
		return
	if seconds == _last_seconds:
		return
	_last_seconds = seconds
	phase = fposmod(START_PHASE + seconds / CYCLE_SECONDS, 1.0)
	var height := sin(phase * TAU)
	var daylight := smoothstep(-0.22, 0.26, height)
	var warmth := 1.0 - smoothstep(0.10, 0.72, height)
	var dusk := 1.0 - daylight
	var always_night := float(_palette.get("night", 0.0))
	# A biome that is always night is already in its own night colours, so the
	# clock only ever adds to the ones that are not.
	var turn := dusk * (1.0 - always_night)
	warmth *= 1.0 - always_night
	darkness = maxf(dusk, always_night)
	sun.rotation_degrees.x = -42.0 * height / sin(START_PHASE * TAU)
	if always_night > 0.5:
		# Moonlight does not rise and set with the afternoon.
		sun.rotation_degrees.x = -42.0
		height = 1.0
	sun.light_color = (_palette["sun"] as Color).lerp(Color("ffac70"), warmth)
	sun.light_energy = _light.x * smoothstep(-0.08, 0.50, height) \
		* float(_palette.get("sun_energy", 1.0))
	sun.visible = sun.light_energy > 0.001
	fill.light_color = (_palette["fill"] as Color).lerp(Color("96b5e1"), turn)
	fill.light_energy = lerpf(_light.y, _light.y * 1.7, darkness)
	hero.light_color = Color("fff0d8")
	hero.light_energy = 0.46 * darkness
	hero.visible = hero.light_energy > 0.001
	environment.ambient_light_color = (_palette["ambient"] as Color).lerp(Color("a3b9d8"), turn)
	environment.ambient_light_energy = lerpf(_light.z, _light.z * 0.78, turn) \
		* float(_palette.get("ambient_energy", 1.0))
	sky_material.sky_top_color = (_palette["top"] as Color) \
		.lerp(Color("a4829b"), warmth * 0.7).lerp(Color("172b48"), turn)
	var horizon := (_palette["horizon"] as Color).lerp(Color("efa575"), warmth) \
		.lerp(Color("526b87"), turn)
	sky_material.sky_horizon_color = horizon
	sky_material.ground_horizon_color = horizon
	sky_material.ground_bottom_color = (_palette["ground"] as Color).lerp(Color("293448"), turn)
	glow_color = sun.light_color
	# Distance fades toward the sky above the horizon, not the bright line itself.
	environment.fog_light_color = horizon.lerp(sky_material.sky_top_color, 0.45)
