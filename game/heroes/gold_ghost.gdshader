shader_type spatial;
// The golden toilet as seen through junk: a warm outline with a faint fill.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, shadows_disabled;
stencil_mode read, compare_not_equal, 77;
#include "res://game/heroes/studio.gdshaderinc"

uniform vec3 fill : source_color = vec3(0.95, 0.55, 0.03);
// 1 keeps the colours painted on the model instead of the fill.
uniform float keep_paint = 0.0;
uniform vec3 line : source_color = vec3(1.0, 0.92, 0.55);
// Junk in front of a ball of this size around the toilet counts as hiding it.
const float FIT = 0.35;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 middle = MODELVIEW_MATRIX[3].xyz;
	vec2 off = at.xy - middle.xy;
	float size = FIT * length(MODEL_MATRIX[0].xyz);
	vec3 front = at;
	front.z = max(at.z, middle.z + sqrt(max(size * size - dot(off, off), 0.0)));
	vec4 seen = PROJECTION_MATRIX * vec4(at, 1.0);
	vec4 judged = PROJECTION_MATRIX * vec4(front, 1.0);
	POSITION = vec4(seen.xy, judged.z / judged.w * seen.w, seen.w);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 2.2);
	float lines = 0.5 + 0.5 * sin((VERTEX.y + TIME * 0.12) * 90.0);
	vec3 body = mix(fill * min(studio(reflect(-VIEW, NORMAL)), vec3(1.6)), COLOR.rgb * (0.55 + 0.5 * facing), keep_paint);
	ALBEDO = mix(body, line * 1.2, edge * (1.0 - 0.6 * keep_paint)) * (0.94 + 0.12 * lines);
	ALPHA = (0.9 + 0.1 * edge) * (0.97 + 0.03 * lines);
}
