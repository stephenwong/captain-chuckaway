shader_type spatial;
// Dust drifting up the rescue beam towards the pod.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

uniform vec3 colour : source_color = vec3(1.0, 0.85, 0.5);
uniform float power = 1.0;
// How far apart the pod and the deep end are, which side the pod is on, and the size of the opening.
uniform float side = 1.0;
uniform float pod_at = 1.0;
uniform float depth = 1.05;
uniform vec2 opening = vec2(1.5, 0.75);

varying float light;
varying vec2 corner;

void vertex() {
	float life = fract(TIME * mix(0.22, 0.5, COLOR.r) + COLOR.g * 9.0);
	float rise = life * life * (1.6 - 0.6 * life);
	float turn = COLOR.b * TAU * 3.0 + life * 2.5;
	float open = mix(0.9, 0.06, smoothstep(0.1, 1.0, rise)) * sqrt(COLOR.a);
	vec3 at = vec3(side * mix(-depth * 0.9, pod_at, rise), cos(turn) * open * opening.x, sin(turn) * open * opening.y);
	light = smoothstep(0.0, 0.2, life) * smoothstep(1.0, 0.85, life);
	corner = UV * 2.0 - 1.0;
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	VERTEX.xy += corner * mix(0.03, 0.07, COLOR.r);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float glow = max(0.0, 1.0 - length(corner));
	ALBEDO = (colour * glow + vec3(1.0) * pow(glow, 4.0)) * light * power * 0.9;
}
