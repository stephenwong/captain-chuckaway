shader_type spatial;
// A dark line around the golden toilet, so that it never melts into bright junk around it.
render_mode unshaded, blend_mix, cull_front, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 77;

uniform float thickness = 0.045;
uniform vec3 ink : source_color = vec3(0.13, 0.05, 0.16);

void vertex() {
	VERTEX = VERTEX * 1.02 + NORMAL * thickness;
}

void fragment() {
	ALBEDO = ink;
	ALPHA = 0.92;
}
