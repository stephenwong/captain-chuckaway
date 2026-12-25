// The hatch's energy field. UV runs from 0 to 1 over a square a little larger than the hole.
uniform vec3 light : source_color = vec3(0.31, 0.96, 0.90);
uniform float half_size = 0.85;
uniform float reach = 1.0;
uniform float flow = 0.0;
uniform float near = 0.0;
uniform float burst = 0.0;

float square(vec2 at, float size, float corner) {
	vec2 away = abs(at) - size + corner;
	return length(max(away, 0.0)) + min(max(away.x, away.y), 0.0) - corner;
}

// Rings that shrink towards the middle, so the eye is led into the hole.
vec2 field(vec2 uv) {
	vec2 at = (uv * 2.0 - 1.0) * reach;
	float edge = square(at, half_size, 0.16);
	float inside = 1.0 - smoothstep(-0.02, 0.01, edge);
	float depth = clamp(-edge / half_size, 0.0, 1.0);
	float wave = fract(depth * 2.0 - flow * 0.5);
	float ring = smoothstep(0.55, 0.97, wave) * (1.0 - smoothstep(0.97, 1.0, wave));
	float rim = exp(-abs(edge) * 16.0);
	float line = 1.0 - smoothstep(0.028, 0.045, abs(edge + 0.03));
	float shape = inside * (0.12 + ring * 0.42 * (1.0 - depth * 0.4)) + rim * 0.35;
	return vec2(shape, line);
}
