shader_type spatial;
// The core as seen through junk. Drawn on one ball that just fits around the cage: the ball
// inside and both sides of the cage are worked out by following the line of sight through it.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, shadows_disabled;
stencil_mode read, compare_not_equal, 77;
#include "res://game/heroes/noise.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.0, 0.36, 0.7);
uniform vec3 bright : source_color = vec3(0.16, 0.92, 0.95);
uniform vec3 bars : source_color = vec3(0.05, 0.09, 0.22);
// Sizes compared with the outer ball.
const float HEART = 0.77;
const float BAR = 0.1;

varying vec3 place;
varying vec3 sight;

void vertex() {
	place = VERTEX;
	sight = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// Anything nearer than the middle of the core counts as hiding it.
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 seen = PROJECTION_MATRIX * vec4(at, 1.0);
	vec4 judged = PROJECTION_MATRIX * vec4(at.xy, MODELVIEW_MATRIX[3].z, 1.0);
	POSITION = vec4(seen.xy, judged.z / judged.w * seen.w, seen.w);
}

float cage(vec3 p) {
	vec3 far = abs(p);
	float nearest = min(far.x, min(far.y, far.z));
	float soft = fwidth(nearest) + 0.004;
	float ring = 1.0 - smoothstep(BAR - soft, BAR + soft, nearest);
	float joint = smoothstep(0.984, 0.988, max(far.x, max(far.y, far.z)));
	return max(ring, joint);
}

void fragment() {
	vec3 p = normalize(place);
	vec3 along = normalize(place - sight);
	float middle = -dot(p, along);
	mat3 turn = transpose(cage_turn(TIME));
	float front = cage(turn * p);
	float back = cage(turn * normalize(p + along * 2.0 * middle));
	float closest = 1.0 - middle * middle;
	float inside = HEART * HEART - closest;
	float soft = fwidth(closest) * 1.2;
	float heart = smoothstep(-soft, soft, inside);
	vec3 hit = normalize(p + along * (middle - sqrt(max(inside, 0.0))));
	float facing = clamp(-dot(hit, along), 0.0, 1.0);
	vec2 swirl = plasma(hit, TIME);
	float beat = 0.92 + 0.08 * sin(TIME * 2.6);

	vec3 ball = mix(deep, bright * 0.85, smoothstep(0.25, 0.8, swirl.y)) + bright * swirl.x * 0.95;
	ball = mix(ball, vec3(1.1, 1.5, 1.55), pow(facing, 7.0) * (0.3 + 0.7 * swirl.x));
	ball += bright * pow(1.0 - facing, 3.0) * 0.8;
	// Dark between the bars, so it stands out from bright junk too.
	vec4 seen = vec4(deep * 0.35, 0.5);
	seen = mix(seen, vec4(bars, 0.85), back * (1.0 - heart));
	seen = mix(seen, vec4(ball * beat, 0.95 + 0.05 * swirl.x), heart);
	seen = mix(seen, vec4(bars, 0.98), front);
	// A bright line around the outside, and thin lines sweeping down it.
	float rim = smoothstep(0.45, 0.08, middle);
	seen = mix(seen, vec4(bright * 1.6, 0.95), rim);
	float lines = 0.5 + 0.5 * sin((VERTEX.y + TIME * 0.12) * 90.0);
	ALBEDO = seen.rgb * (0.96 + 0.08 * lines);
	// The bars stay solid. Otherwise bright junk behind them shows as stripes.
	ALPHA = mix(seen.a * (0.95 + 0.05 * lines), 1.0, front);
}
