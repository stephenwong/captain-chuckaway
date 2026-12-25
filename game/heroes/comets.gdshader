shader_type spatial;
// Little sparks with tails, circling the core. They show through junk, but hide behind the ball.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

uniform vec3 colour : source_color = vec3(0.12, 0.86, 1.0);
uniform float width = 0.032;

varying float light;

// COLOR holds four dice rolls for each spark. UV.x runs down its tail and UV.y is the side of it.
void vertex() {
	float speed = mix(1.6, 2.9, COLOR.r) * (COLOR.g > 0.5 ? 1.0 : -1.0);
	float turn = COLOR.g * 40.0 + TIME * speed - UV.x * 1.15 * sign(speed);
	float radius = mix(0.64, 0.76, COLOR.b);
	float lean = COLOR.a * TAU;
	float tip = (COLOR.r * 7.0 - floor(COLOR.r * 7.0) - 0.5) * 2.2;
	vec3 a = vec3(cos(lean), 0.0, sin(lean));
	vec3 b = vec3(-sin(lean) * sin(tip), cos(tip), cos(lean) * sin(tip));
	vec3 at = (a * cos(turn) + b * sin(turn)) * radius;
	vec3 way = -a * sin(turn) + b * cos(turn);
	vec3 middle = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 seen = mat3(VIEW_MATRIX) * at;
	vec3 side = normalize(cross(mat3(VIEW_MATRIX) * way, vec3(0.0, 0.0, 1.0)) + vec3(0.0001));
	VERTEX = middle + seen + side * UV.y * width * (1.0 - UV.x * 0.85);
	NORMAL = vec3(0.0, 0.0, 1.0);
	light = seen.z > 0.0 ? 1.0 : smoothstep(0.5, 0.6, length(seen.xy));
}

void fragment() {
	// The first bit of the strip is a round head, and the rest thins out behind it.
	float before = max(0.06 - UV.x, 0.0) / 0.06;
	float across = clamp(1.0 - length(vec2(UV.y, before)), 0.0, 1.0);
	float tail = 1.0 - UV.x;
	ALBEDO = mix(colour, vec3(1.0), across * tail * tail * 0.4) * across * tail * tail * light * 1.4;
}
