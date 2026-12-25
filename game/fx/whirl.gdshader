shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;
// A whirlpool lying flat over the hatch.

uniform float age = 0.0;
uniform float turning = 7.0;
/** 0 is closed and 1 is as wide as it goes. */
uniform float open = 1.0;
uniform float strength = 1.0;
uniform vec3 deep : source_color = vec3(0.02, 0.1, 0.5);
uniform vec3 foam : source_color = vec3(0.8, 0.95, 1.0);
uniform float power = 1.2;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) / max(open, 0.01);
	float angle = atan(p.y, p.x);
	float twist = angle + 3.2 * log(r + 0.08) + age * turning;
	float arms = 0.5 + 0.5 * sin(twist * 3.0);
	float fine = 0.5 + 0.5 * sin(twist * 7.0 + r * 9.0 + 1.3);
	float white = smoothstep(0.72, 0.95, arms) * 0.9 + smoothstep(0.86, 1.0, fine) * 0.5;
	float hole = smoothstep(0.24, 0.1, r);
	float edge = 1.0 - smoothstep(0.7, 1.0, r + 0.08 * sin(angle * 5.0 - age * 6.0));
	float rim = exp(-pow((r - 0.2) / 0.05, 2.0));
	vec3 colour = mix(deep * (0.5 + arms), foam * power, clamp(white * smoothstep(0.1, 0.5, r) + rim, 0.0, 1.0));
	ALBEDO = mix(colour, vec3(0.0, 0.005, 0.02), hole);
	ALPHA = edge * strength * clamp(0.78 + white * 0.4 + rim + hole, 0.0, 1.0);
}
