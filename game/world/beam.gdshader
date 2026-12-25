shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Soft light falling from the chute to the ship below.
uniform vec3 light : source_color = vec3(0.30, 0.86, 1.0);
uniform float flow = 0.0;
uniform float near = 0.0;
uniform float burst_at = 2.0;

void fragment() {
	float down = UV.y;
	// Fades at the outline, so the cone reads as light and not as a solid thing.
	float soft = pow(abs(dot(NORMAL, VIEW)), 2.2);
	float wave = fract(down * 4.0 - flow * 0.42);
	float ring = smoothstep(0.5, 0.95, wave) * (1.0 - smoothstep(0.95, 1.0, wave));
	float streak = 0.75 + 0.25 * sin(UV.x * 75.0 + sin(UV.x * 31.0) * 2.0);
	float fade = pow(1.0 - down, 1.3) * smoothstep(0.0, 0.04, down);
	float shock = exp(-abs(down - burst_at) * 6.0);
	ALBEDO = light * soft * fade * (0.13 * streak + ring * 0.12 + near * 0.10 + shock * 1.3);
}
