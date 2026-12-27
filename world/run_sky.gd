extends MeshInstance3D

## The sky behind the run: a gradient, a sun or moon, stars and drifting
## clouds.
##
## A `ProceduralSkyMaterial` seen through an orthographic camera fans out in
## bands from a point below the frame, so the run draws its own: one quad held
## at the back of the camera's view, in `daylight.gd`'s colours. The clouds are
## real toy clouds on a very slow layer of their own.

const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const Daylight = preload("res://games/dolces_adventure/world/daylight.gd")

const DISTANCE := 150.0
## Where the sun hangs, as a fraction of the frame. High and ahead of her,
## where the light on her face comes from.
const SUN_AT := Vector2(0.80, 0.20)

const SHADER := "
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled, depth_draw_never;
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground : source_color;
uniform vec3 glow : source_color;
uniform float night;
uniform float aspect;
uniform float horizon_at;
uniform vec2 sun_at;
uniform float drift;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	float climb = clamp((horizon_at - UV.y) / max(horizon_at, 0.001), 0.0, 1.0);
	vec3 color = mix(horizon, top, pow(climb, 0.72));
	vec2 offset = (UV - sun_at) * vec2(aspect, 1.0);
	float away = length(offset);
	color = mix(color, glow, (0.42 * exp(-away * 6.5) + 0.16 * exp(-away * 2.2)) * (1.0 - night * 0.7));
	float disc = smoothstep(0.052, 0.049, away);
	// The moon is the same disc with a bite of shadow out of it.
	float bite = smoothstep(0.050, 0.056, length(offset - vec2(0.022, -0.012)));
	color = mix(color, mix(vec3(1.0, 0.93, 0.74), vec3(0.93, 0.92, 0.82) * bite + color * (1.0 - bite),
		smoothstep(0.35, 0.65, night)), disc);
	vec2 cell = vec2(UV.x * aspect + drift, UV.y) * 26.0;
	vec2 id = floor(cell);
	float chance = hash(id);
	vec2 at = vec2(hash(id + 7.1), hash(id + 3.7)) * 0.7 + 0.15;
	float star = smoothstep(0.075 * chance + 0.012, 0.0, length(fract(cell) - at)) * step(0.72, chance);
	color += vec3(0.95, 0.93, 0.85) * star * night * smoothstep(0.15, 0.5, climb) * (1.0 - disc);
	// A breath of noise, so a dark gradient cannot band.
	color += (hash(FRAGCOORD.xy) - 0.5) / 160.0;
	// Anything the scenery leaves uncovered below the skyline is distant land.
	color = mix(color, ground, smoothstep(horizon_at, horizon_at + 0.004, UV.y));
	ALBEDO = color;
}
"

var _finish: ShaderMaterial


func _init() -> void:
	name = "Sky"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	var shader := Shader.new()
	shader.code = SHADER
	_finish = ShaderMaterial.new()
	_finish.shader = shader
	material_override = _finish
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	position = Vector3(0, 0, -DISTANCE)


## Fills an orthographic view `view` metres in size. `horizon_at` is how far
## down the frame the backdrop's ground line is; `drift` slides the stars.
func present(view: Vector2, daylight: Daylight, horizon_at: float, drift: float) -> void:
	scale = Vector3(view.x * 1.02, view.y * 1.02, 1.0)
	_finish.set_shader_parameter("top", daylight.sky_material.sky_top_color)
	_finish.set_shader_parameter("horizon", daylight.sky_material.sky_horizon_color)
	_finish.set_shader_parameter("ground", daylight.sky_material.ground_bottom_color)
	_finish.set_shader_parameter("glow", daylight.glow_color)
	_finish.set_shader_parameter("night", daylight.darkness)
	_finish.set_shader_parameter("aspect", view.x / maxf(view.y, 0.001))
	_finish.set_shader_parameter("horizon_at", clampf(horizon_at, 0.05, 1.0))
	_finish.set_shader_parameter("sun_at", SUN_AT)
	_finish.set_shader_parameter("drift", drift)
