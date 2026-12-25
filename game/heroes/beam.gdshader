shader_type spatial;
// The rescue beam: soft light that thins out at its edges, with bands running up to the pod.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled;
#include "res://game/heroes/noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0, 0.68, 0.14);
uniform float power = 1.0;

// UV.x is 0 at the pod and 1 deep inside the hold. UV.y goes around.
void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float body = smoothstep(0.0, 0.75, facing);
	float run = UV.x * 3.2 + TIME * 0.75;
	float band = pow(0.5 + 0.5 * cos(fract(run) * TAU), 6.0);
	float streak = cloud(vec3(cos(UV.y * TAU) * 5.0 + 20.0, sin(UV.y * TAU) * 5.0 + 20.0, UV.x * 2.0 + TIME * 0.9 + 5.0));
	float near_pod = pow(1.0 - UV.x, 2.0);
	float fade = 1.0 - smoothstep(0.72, 1.0, UV.x);
	float light = body * (0.05 + 0.1 * streak * streak + 0.35 * near_pod) + body * band * 0.13 * (0.4 + near_pod);
	ALBEDO = mix(colour, vec3(1.0, 0.93, 0.7), clamp(power - 1.0, 0.0, 1.0) * 0.4) * (0.9 + 0.3 * band);
	// At rest it is thin enough to show the colours of the junk inside. A catch lights it up fully.
	float strength = mix(0.5, 0.85, clamp(power - 1.0, 0.0, 1.0));
	ALPHA = clamp(light * fade * power * strength, 0.0, 0.42);
}
