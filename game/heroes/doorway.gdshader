shader_type spatial;
// The bright frame on the wall where the toilet can be caught. Lights chase around it.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.76, 0.2);
uniform float power = 1.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float chase = pow(0.5 + 0.5 * cos((UV.y * 6.0 - TIME * 0.55) * TAU), 5.0);
	ALBEDO = mix(colour, vec3(1.0, 0.95, 0.75), chase * facing) * (0.95 + chase * 0.9) * power;
	ALPHA = clamp((0.32 + 0.6 * chase) * smoothstep(0.0, 0.5, facing) * min(power, 1.0), 0.0, 1.0);
}
