shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Now and then a shooting star crosses the sky, far behind everything, wherever you are looking.
uniform float wait = 9.0;
uniform float flight = 0.9;
uniform float far = 700.0;
varying float shine;

float dice(float seed) {
	return fract(sin(seed * 91.345) * 47453.5453);
}

void vertex() {
	float turn = floor(TIME / wait);
	float along = clamp((TIME - turn * wait) / flight, 0.0, 1.0);
	// Places are parts of the distance, so they stay inside the narrow view.
	vec2 from = vec2(mix(-0.02, 0.2, dice(turn)), mix(0.12, 0.34, dice(turn + 7.0)));
	vec2 way = normalize(vec2(-1.0, mix(-0.75, -0.3, dice(turn + 3.0))));
	vec2 side = vec2(-way.y, way.x);
	vec2 at = from + way * along * 0.17 + way * VERTEX.x * 0.045 + side * VERTEX.y * 0.0017;
	shine = sin(along * 3.14159);
	POSITION = PROJECTION_MATRIX * vec4(at * far, -far, 1.0);
}

void fragment() {
	float tail = pow(UV.x, 3.0) * smoothstep(1.0, 0.96, UV.x);
	float thin = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = vec3(0.85, 0.92, 1.0) * tail * thin * shine * 1.8;
}
