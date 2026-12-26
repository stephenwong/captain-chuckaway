shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Steam that starts thin at the hot tap, then spreads and fades as it rises.
uniform float amount = 1.0;

float dots(vec2 at) {
	return fract(sin(dot(at, vec2(41.3, 289.1))) * 4375.5);
}

float cloud(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = fract(at);
	part *= part * (3.0 - 2.0 * part);
	return mix(
		mix(dots(cell), dots(cell + vec2(1, 0)), part.x),
		mix(dots(cell + vec2(0, 1)), dots(cell + vec2(1, 1)), part.x), part.y
	);
}

void fragment() {
	// 0 at the tap and 1 at the top.
	float up = 0.5 - UV2.y * 0.5;
	float time = mod(TIME, 600.0);
	float bend = (cloud(vec2(3.0, up * 3.0 - time * 0.5)) - 0.5) * 1.1 * up;
	float middle = -0.5 + 0.6 * up + bend;
	float wide = mix(0.12, 0.62, sqrt(up));
	float column = smoothstep(1.0, 0.1, abs(UV2.x - middle) / wide);
	vec2 at = vec2(UV2.x * 3.0 + bend, up * 4.0 - time * 0.8);
	float puffs = smoothstep(0.3, 0.72, cloud(at) * 0.65 + cloud(at * 2.3 + 7.0) * 0.35);
	float ends = smoothstep(0.0, 0.08, up) * smoothstep(1.0, 0.55, up) * smoothstep(1.0, 0.8, abs(UV2.x));
	ALBEDO = vec3(0.94, 0.93, 1.0);
	ALPHA = amount * column * puffs * ends * 0.95;
}
