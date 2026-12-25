shader_type spatial;
// Draws nothing, but marks where a hero can really be seen, so its see-through copy keeps off those spots.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
stencil_mode write, compare_always, 77;
#include "res://game/heroes/noise.gdshaderinc"

// 1 for the cage, which turns.
uniform float turns = 0.0;

void vertex() {
	VERTEX = mix(VERTEX, cage_turn(TIME) * VERTEX, turns);
	// A hair closer to the player than the real thing, so that the two never fight.
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seen.xyz *= 1.0 - 0.02 / length(seen.xyz);
	POSITION = PROJECTION_MATRIX * seen;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
