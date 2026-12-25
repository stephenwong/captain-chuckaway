shader_type spatial;
// The dark cage around the core. It turns slowly, and its inner faces catch the light of the ball.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://game/heroes/noise.gdshaderinc"

uniform vec3 shine : source_color = vec3(0.31, 0.96, 0.9);

varying vec3 inward;

void vertex() {
	mat3 turn = cage_turn(TIME);
	// Faces that look at the ball are lit by it.
	inward = vec3(clamp(dot(NORMAL, -normalize(VERTEX)) * 0.8 + 0.35, 0.0, 1.0));
	VERTEX = turn * VERTEX;
	NORMAL = turn * NORMAL;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	METALLIC = 0.35;
	ROUGHNESS = 0.3;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float beat = 0.8 + 0.2 * sin(TIME * 2.6);
	EMISSION = shine * inward.x * inward.x * 0.9 * beat + vec3(0.25, 0.4, 0.8) * edge * 0.35
		+ shine * COLOR.a * 2.2 * beat;
}
