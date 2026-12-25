shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// The same hatch, drawn faintly over the junk that covers it, so you always know where to aim.
#include "hatch.gdshaderinc"

void fragment() {
	vec2 glow = field(UV);
	float pulse = 0.85 + 0.15 * sin(flow * 3.0);
	vec2 at = (UV * 2.0 - 1.0) * reach;
	// A dark edge on both sides of the line keeps it clear on top of bright toys.
	float shade = exp(-pow((square(at, half_size, 0.16) + 0.03) * 13.0, 2.0)) * 0.42;
	float bright = clamp((glow.x * 0.85 + glow.y * 0.85) * pulse * (1.0 + near * 0.35), 0.0, 0.95);
	ALPHA = max(bright, shade);
	ALBEDO = light * mix(0.04, 1.0, bright / max(ALPHA, 0.001));
}
