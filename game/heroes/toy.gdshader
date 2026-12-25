shader_type spatial;
// Glossy painted plastic. Colours come from the model. Painted lamps glow, and can take turns to blink.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://game/heroes/nearer.gdshaderinc"

uniform float roughness = 0.32;
uniform float lamp_power = 2.6;
// How fast the lamps chase each other around. UV.x says where each lamp is, and UV.y = 1 marks one.
uniform float chase = 5.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.55;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float blink = mix(1.0, 0.02 + pow(0.5 + 0.5 * sin(TIME * chase - UV.x * TAU * 2.0), 3.0), UV.y);
	EMISSION = COLOR.rgb * (0.05 + edge * 0.4) + COLOR.rgb * COLOR.a * lamp_power * blink;
}
