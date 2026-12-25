shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// A faint wall of light standing on the hatch's edge. It shows over the junk, to mark the way out.
uniform vec3 light : source_color = vec3(0.31, 0.96, 0.90);
uniform float flow = 0.0;
uniform float near = 0.0;
uniform float burst = 0.0;

void fragment() {
	float up = 1.0 - UV.y;
	float streak = 0.72 + 0.28 * sin(UV.x * 38.0 + flow * 0.8) * sin(UV.x * 17.0 - flow * 0.5);
	// Soft bars slide down towards the hatch.
	float wave = fract(up * 1.6 + flow * 0.45);
	float bar = smoothstep(0.0, 0.12, wave) * (1.0 - smoothstep(0.12, 0.6, wave));
	float ends = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x);
	float power = 0.10 + 0.09 * bar + 0.16 * near + 0.9 * burst;
	ALBEDO = light * power * streak * pow(1.0 - up, 2.4) * mix(0.7, 1.0, ends);
}
