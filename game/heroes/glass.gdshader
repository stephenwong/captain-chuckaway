shader_type spatial;
// The pod's glass dome: clear in the middle, bright at the edge, with two painted highlights.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.72, 0.8, 1.0);

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - facing, 2.2);
	float shine = smoothstep(0.975, 0.99, dot(NORMAL, normalize(vec3(-0.45, 0.62, 0.65))));
	shine += 0.6 * smoothstep(0.992, 0.997, dot(NORMAL, normalize(vec3(-0.1, 0.72, 0.68))));
	ALBEDO = tint * (0.8 + edge * 0.7) + shine;
	ALPHA = clamp(0.2 + edge * 0.65 + shine, 0.0, 1.0);
}
