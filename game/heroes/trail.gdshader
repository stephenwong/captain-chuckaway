shader_type spatial;
// One golden star in a trail. It always faces the player.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled;

uniform vec3 colour : source_color = vec3(1.0, 0.74, 0.22);

void vertex() {
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * middle;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	vec2 a = abs(at);
	float star = max(0.0, 1.0 - length(vec2(a.x, a.y * 6.0))) + max(0.0, 1.0 - length(vec2(a.x * 6.0, a.y)));
	float heart = pow(max(0.0, 1.0 - length(at)), 3.0);
	ALBEDO = colour * star + vec3(1.0, 0.95, 0.8) * heart * 1.0;
}
