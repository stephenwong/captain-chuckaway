shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "hatch.gdshaderinc"

void fragment() {
	vec2 glow = field(UV);
	float pulse = 0.85 + 0.15 * sin(flow * 3.0);
	ALBEDO = light * (glow.x * (0.9 + near * 1.3) * pulse + glow.y * (1.1 + near * 0.6) + burst * exp(-length(UV - 0.5) * 3.0) * 1.8);
}
