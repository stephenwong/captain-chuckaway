shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Thousands of stars in one go. Each has its own colour, and its own moment to twinkle.
varying float shine;
varying float sparkle;

void vertex() {
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + CAMERA_POSITION_WORLD;
	float size = INSTANCE_CUSTOM.x;
	sparkle = INSTANCE_CUSTOM.w;
	vec4 seen = VIEW_MATRIX * vec4(centre, 1.0);
	seen.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * seen;
	float beat = sin(TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.y * 6.2831);
	shine = 0.78 + 0.22 * beat;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float dot_shape = exp(-far * far * 30.0) * 1.25 + 0.10 * exp(-far * 4.5);
	float cross_shape = exp(-abs(at.x) * 34.0) * exp(-abs(at.y) * 4.5) + exp(-abs(at.y) * 34.0) * exp(-abs(at.x) * 4.5);
	float shape = mix(dot_shape, exp(-far * far * 60.0) * 1.4 + cross_shape * 0.55 + exp(-far * 5.0) * 0.2, sparkle);
	ALBEDO = COLOR.rgb * shape * shine * smoothstep(1.0, 0.7, far);
}
