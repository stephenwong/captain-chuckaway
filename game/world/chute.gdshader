shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The tube under the hatch. Rings of light run down it. UV.y is 0 at the top and 1 at the bottom.
uniform vec3 light : source_color = vec3(0.31, 0.96, 0.90);
uniform float rings = 3.0;
uniform float flow = 0.0;
uniform float near = 0.0;
// Where the flash of a passing core has got to, from 0 at the top to 1 at the bottom.
uniform float burst_at = 2.0;

void fragment() {
	float wave = fract(UV.y * rings - flow * 0.6);
	float ring = smoothstep(0.62, 0.9, wave) * (1.0 - smoothstep(0.93, 0.99, wave));
	float side = abs(UV.x - 0.5) * 2.0;
	float edge = smoothstep(0.93, 0.99, side);
	float shock = exp(-abs(UV.y - burst_at) * 7.0);
	float power = 0.10 + ring * (0.55 + near * 0.5) + edge * 0.18 + shock * 1.6;
	ALBEDO = light * power * mix(1.0, 0.75, UV.y);
}
