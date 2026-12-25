shader_type spatial;
// The heart of the core: a ball of swirling energy with a white-hot middle.
render_mode unshaded, shadows_disabled;
#include "res://game/heroes/noise.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.0, 0.28, 0.62);
uniform vec3 bright : source_color = vec3(0.16, 0.92, 0.95);

varying vec3 place;

void vertex() {
	place = normalize(VERTEX);
	VERTEX *= 1.0 + 0.025 * sin(TIME * 2.6);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 swirl = plasma(place, TIME);
	float beat = 0.9 + 0.1 * sin(TIME * 2.6);
	vec3 colour = mix(deep, bright * 0.85, smoothstep(0.2, 0.75, swirl.y));
	colour += bright * swirl.x * 0.6;
	colour = mix(colour, vec3(1.5, 1.7, 1.7), pow(facing, 9.0) * (0.25 + 0.6 * swirl.x));
	colour += bright * 0.9 * pow(1.0 - facing, 2.0);
	ALBEDO = colour * beat;
}
