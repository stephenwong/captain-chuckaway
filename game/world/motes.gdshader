shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Dust or snow drifting far behind the hold.
uniform vec3 tint : source_color = vec3(0.7, 0.75, 1.0);
uniform float strength = 0.35;
uniform vec3 drift = vec3(0.0, -0.05, 0.0);
uniform float sway = 0.4;
uniform float tall = 50.0;
varying float shine;

void vertex() {
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = INSTANCE_CUSTOM.y * 6.2831;
	centre += drift * TIME * (0.6 + 0.8 * INSTANCE_CUSTOM.z);
	centre.y = mod(centre.y + tall * 0.5, tall) - tall * 0.5;
	centre.x += sin(TIME * 0.35 + phase) * sway;
	centre.z += cos(TIME * 0.28 + phase * 1.7) * sway;
	vec4 seen = VIEW_MATRIX * vec4(centre, 1.0);
	seen.xy += VERTEX.xy * INSTANCE_CUSTOM.x;
	POSITION = PROJECTION_MATRIX * seen;
	float ends = smoothstep(tall * 0.5, tall * 0.4, abs(centre.y));
	shine = strength * ends * (0.6 + 0.4 * sin(TIME * 0.7 + phase * 3.0));
}

void fragment() {
	float far = length(UV * 2.0 - 1.0);
	ALBEDO = tint * shine * (exp(-far * far * 9.0) * 1.3 + 0.12 * exp(-far * far * 2.0)) * smoothstep(1.0, 0.7, far);
}
