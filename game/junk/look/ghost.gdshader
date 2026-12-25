shader_type spatial;
// A faint copy that shows through the pile, to point out a buried piece.
render_mode unshaded, depth_test_disabled, blend_mix, fog_disabled, shadows_disabled;

varying vec3 paint;

void vertex() {
	paint = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float pulse = 0.5 + 0.5 * sin(TIME * 5.0);
	ALBEDO = mix(paint * 1.3, vec3(1.0), 0.06 + 0.35 * edge);
	ALPHA = 0.28 + 0.15 * pulse + 0.6 * edge;
}
