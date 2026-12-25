shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The glow of air just outside a planet, stronger on its sunny side.
uniform vec3 air : source_color;
uniform vec3 sun = vec3(-0.6, 0.6, 0.3);
// The planet's radius as a part of this square's half width.
uniform float inner = 0.62;
varying vec3 out_dir;

void vertex() {
	vec4 seen = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	seen.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * seen;
	out_dir = (INV_VIEW_MATRIX * vec4(VERTEX.xy, 0.0, 0.0)).xyz;
}

void fragment() {
	float far = length(UV * 2.0 - 1.0);
	float glow = pow(clamp((1.0 - far) / (1.0 - inner), 0.0, 1.0), 2.6);
	float side = smoothstep(-0.5, 0.9, dot(normalize(out_dir + vec3(0.0001)), normalize(sun)));
	ALBEDO = air * glow * (0.10 + 0.62 * side) * step(inner * 0.9, far);
}
