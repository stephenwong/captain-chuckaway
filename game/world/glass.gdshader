shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Glass you only notice at its edges. UV2 holds the pane's size in metres.
uniform vec3 tint : source_color = vec3(0.62, 0.72, 1.0);
instance uniform float clear = 1.0;

void fragment() {
	vec2 at = UV * UV2;
	vec2 gap = min(at, UV2 - at);
	float side = min(gap.x, gap.y);
	float line = 1.0 - smoothstep(0.015, 0.05, side);
	float haze = exp(-side * 5.0) * 0.07;
	float slant = at.x * 0.55 + at.y * 0.35;
	float sheen = smoothstep(1.75, 1.95, slant) * (1.0 - smoothstep(2.35, 2.4, slant))
		+ 0.6 * smoothstep(2.5, 2.52, slant) * (1.0 - smoothstep(2.6, 2.62, slant));
	ALBEDO = tint;
	ALPHA = (line * 0.24 + haze + sheen * 0.026) * clear;
}
