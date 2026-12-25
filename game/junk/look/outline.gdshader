shader_type spatial;
// The bright line around the group under the finger: a slightly fatter, inside-out copy.
// It marks what it covers, so the halo starts where the line ends.
render_mode unshaded, cull_front, skip_vertex_transform, depth_draw_always, fog_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;

// Grows from 0 to 1 as the outline appears.
instance uniform float grown : hint_range(0.0, 1.5), instance_index(0) = 1.0;
uniform float thickness = 0.05;

void vertex() {
	vec3 fat = VERTEX * 1.03 + NORMAL * thickness * grown;
	VERTEX = (MODELVIEW_MATRIX * vec4(fat, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Before the whole pile, like the group itself.
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.5;
}

void fragment() {
	// Far over 1, so that it is pure white and spills light of its own.
	ALBEDO = vec3(2.0, 1.85, 2.0);
	ALPHA = 1.0;
}
