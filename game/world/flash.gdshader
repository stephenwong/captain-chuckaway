shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Lights up the sky for a moment. Brightest behind the hold.
uniform vec3 colour : source_color;
uniform float strength = 0.0;

void fragment() {
	vec2 off = (SCREEN_UV - 0.5) * vec2(1.0, 1.5);
	ALBEDO = colour * strength * (0.12 + 0.55 * exp(-dot(off, off) * 5.0));
}
