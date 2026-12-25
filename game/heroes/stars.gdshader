shader_type spatial;
// Four-pointed twinkles that rise and fade, all moved here so they cost almost nothing.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

uniform vec3 colour : source_color = vec3(1.0, 0.86, 0.42);
uniform float size = 0.13;

varying float light;
varying vec2 corner;

// COLOR holds four dice rolls. The last one is how far this star rises.
void vertex() {
	float life = fract(TIME * mix(0.55, 0.95, COLOR.r) + COLOR.g * 9.0);
	float turn = COLOR.b * TAU * 3.0;
	float up = COLOR.r * 1.1 - 0.5;
	vec3 at = vec3(cos(turn) * 0.52, up, sin(turn) * 0.52);
	at.y += life * COLOR.a * 1.1;
	at.x += sin(life * 5.0 + turn) * 0.06 * COLOR.a;
	light = sin(life * PI);
	light *= light;
	float big = size * mix(1.7, 0.8, COLOR.a) * light;
	corner = UV * 2.0 - 1.0;
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + at * length(MODEL_MATRIX[0].xyz), 1.0)).xyz;
	VERTEX.xy += corner * big;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 a = abs(corner);
	float cross_shape = max(0.0, 1.0 - length(vec2(a.x, a.y * 7.0))) + max(0.0, 1.0 - length(vec2(a.x * 7.0, a.y)));
	float heart = pow(max(0.0, 1.0 - length(corner) * 2.4), 2.0);
	ALBEDO = (colour * cross_shape + vec3(1.0, 0.97, 0.85) * heart * 1.6) * light * 1.5;
}
