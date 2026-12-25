shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The soft glow around a Christmas light. It keeps time with the bulb.
varying float shine;

void vertex() {
	vec4 seen = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	seen.xyz += vec3(VERTEX.xy, 0.08);
	POSITION = PROJECTION_MATRIX * seen;
	float wave = 0.5 + 0.5 * sin(TIME * 2.2 - INSTANCE_CUSTOM.x * 6.2831);
	shine = mix(0.12, 0.6, wave * wave);
}

void fragment() {
	float far = clamp(1.0 - length(UV * 2.0 - 1.0), 0.0, 1.0);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * far * far * far * shine;
}
