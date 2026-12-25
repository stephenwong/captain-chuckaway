shader_type spatial;
// One soft ring of the halo around the group under the finger: a fatter, inside-out copy that
// only adds light. Several rings, each wider and fainter, make a halo that fades outwards.
// Each ring marks what it covers, so pieces that overlap never build up. It also counts as
// being in front of the pile, so that the core and the treasure shine through it untinted.
render_mode unshaded, blend_add, cull_front, skip_vertex_transform, depth_draw_always, depth_test_disabled, fog_disabled, shadows_disabled;
stencil_mode read, write, compare_not_equal, 1;

instance uniform float grown : hint_range(0.0, 1.5), instance_index(0) = 1.0;
// The colour of the light, which is a bright tint of the paint of its kind.
instance uniform vec3 tint : source_color, instance_index(1) = vec3(1.0, 0.62, 0.93);
uniform float thickness = 0.1;
// How bright it is where it meets the ring inside it, and at its own outer edge.
uniform float inner = 0.3;
uniform float outer = 0.2;

void vertex() {
	vec3 fat = VERTEX * 1.03 + NORMAL * thickness * grown * (1.0 + 0.08 * sin(TIME * 3.5));
	VERTEX = (MODELVIEW_MATRIX * vec4(fat, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.5;
}

void fragment() {
	// The copy turns edge-on at its rim, which tells how close a spot is to the outer edge.
	float inwards = smoothstep(0.0, 0.75, abs(dot(normalize(NORMAL), VIEW)));
	ALBEDO = tint * mix(outer, inner, inwards) * grown;
}
