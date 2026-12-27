shader_type spatial;
// The host's ink with the one thing it leaves out: opacity, for the pulse after
// a hit. She wears the opaque original the rest of the time, so her overlapping
// parts sort properly.
render_mode cull_back, specular_disabled, depth_prepass_alpha;
#include "res://scripts/character_ink.gdshaderinc"

uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	ALBEDO = ink_colour(COLOR.rgb, normalize(NORMAL), normalize(VIEW));
	ROUGHNESS = 1.0;
	ALPHA = opacity;
}
