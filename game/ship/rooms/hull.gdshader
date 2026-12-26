shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// A flame out of the engine's mouth: a pale heart in yellow in orange, with licks running along it.
uniform vec2 whole;
uniform float amount = 1.0;
uniform vec3 rim : source_color = vec3(1.0, 0.27, 0.05);
uniform vec3 body : source_color = vec3(1.0, 0.68, 0.12);
uniform vec3 heart : source_color = vec3(1.0, 0.97, 0.82);

// The middle of the mouth in the picture of the hull, half its width and half its height, in pixels.
const vec2 MOUTH = vec2(41.0, 1824.0);
const vec2 HALF_SIZE = vec2(34.0, 94.0);
const float REACH = 340.0;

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
	vec2 off = UV * whole - MOUTH;
	// Along the flame, which points left and a little down, and across it.
	vec2 way = normalize(vec2(-1.0, 0.16));
	float across = dot(off, vec2(way.y, -way.x)) / HALF_SIZE.y;
	float along = dot(off, way);
	// It starts on the far side of the mouth, which is an oval.
	float start = -HALF_SIZE.x * sqrt(max(1.0 - across * across, 0.0));
	float far = clamp((along - start) / (REACH * (0.72 + 0.28 * amount)), 0.0, 1.0);

	float time = mod(TIME, 600.0);
	float licks = cloud(vec2(far * 5.0 - time * 5.5, across * 2.2 + time * 0.7)) - 0.5;
	licks += (cloud(vec2(far * 11.0 - time * 9.0, across * 4.5)) - 0.5) * 0.5;
	float wave = sin(far * 7.0 - time * 8.0) * 0.12 * far;
	float width = pow(1.0 - far, 0.62) * (1.0 + 0.25 * far) + licks * 0.75 * smoothstep(0.0, 0.5, far);
	float inside = width * min(amount, 1.0) - abs(across + wave);
	inside *= step(start, along);

	vec3 colour = mix(rim, body, smoothstep(0.08, 0.42, inside));
	colour = mix(colour, heart, smoothstep(0.42, 0.85, inside + 0.12 * (1.0 - far)));
	float shape = smoothstep(0.0, 0.14, inside) * smoothstep(1.0, 0.75, far);
	float edge = smoothstep(1.0, 0.8, max(abs(UV2.x), abs(UV2.y)));
	vec3 haze = rim * 0.35 * exp(-3.2 * length(vec2(far * 1.2, across * 0.75))) * edge * step(-HALF_SIZE.x * 3.0, along);
	ALBEDO = (colour * shape + haze * (1.0 - shape)) * min(amount, 1.0);
	// Not quite solid, so it glows over the stars.
	ALPHA = shape * 0.8 * min(amount, 1.0);
}
