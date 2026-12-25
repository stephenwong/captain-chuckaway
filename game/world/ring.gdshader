shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The flat ring round a planet, made of many fine bands. UV runs from -1 to 1.
uniform vec3 colour : source_color;
uniform vec3 sun = vec3(-0.6, 0.6, 0.3);
uniform float planet = 0.46;
varying vec3 flat_at;
varying vec3 flat_sun;

void vertex() {
	flat_at = VERTEX;
	flat_sun = normalize((vec4(normalize(sun), 0.0) * MODEL_MATRIX).xyz);
}

void fragment() {
	float far = length(UV * 2.0 - 1.0);
	float bands = 0.55 + 0.25 * sin(far * 64.0) + 0.20 * sin(far * 151.0 + 1.3);
	bands *= 1.0 - 0.85 * smoothstep(0.012, 0.004, abs(far - 0.80));
	float body = smoothstep(0.60, 0.64, far) * (1.0 - smoothstep(0.94, 0.985, far));
	// Dark where the planet stands between the ring and the sun.
	vec3 at = flat_at;
	float along = dot(at, flat_sun);
	float gap = length(at - flat_sun * along);
	float shade = along < 0.0 ? 1.0 - smoothstep(0.92, 1.04, gap / 1.0) : 0.0;
	ALBEDO = colour * (0.34 + 0.5 * bands) * (1.0 - 0.88 * shade);
	ALPHA = body * (0.25 + 0.6 * bands);
}
