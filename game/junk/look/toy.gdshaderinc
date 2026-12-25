// The glossy toy look that every piece of junk shares. Each piece sets the four numbers
// below for itself, so all of them can use one material.
// Vertex colour: paint, with contact shadow in the alpha. UV: how glassy, how cloth-like.

render_mode specular_disabled;

// 1 when it cannot be tapped yet.
instance uniform float dull : hint_range(0.0, 1.0), instance_index(0) = 0.0;
// 1 when it is lit up.
instance uniform float lit : hint_range(0.0, 1.0), instance_index(1) = 0.0;
// 1 when it is white hot, at the end of being sucked in.
instance uniform float heat : hint_range(0.0, 1.0), instance_index(2) = 0.0;
// 1 inside the hold, where pieces deep in the pile are darker.
instance uniform float in_pile : hint_range(0.0, 1.0), instance_index(3) = 0.0;
// From -0.5 to 0.5, a slightly darker or lighter shade, so that neighbours stand apart.
instance uniform float tone : hint_range(-0.5, 0.5), instance_index(4) = 0.0;
// 1 while a group is held: the whole pile steps back into violet shade, except lit pieces.
// It belongs to the shared paints, so a few numbers dim every piece at once.
uniform float hush : hint_range(0.0, 1.0) = 0.0;

const vec3 GREY = vec3(0.2126, 0.7152, 0.0722);

varying vec3 paint;
varying float open;
varying float depth_shade;
varying float shaded;
varying vec3 place;

// A bright window that glossy things mirror. It hangs up and to the left of the player.
float window(vec3 mirrored, float blur) {
	const vec3 ahead = normalize(vec3(-0.55, 0.78, 0.62));
	const vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), ahead));
	const vec3 above = cross(ahead, side);
	float near = dot(mirrored, ahead);
	vec2 at = vec2(dot(mirrored, side), dot(mirrored, above)) / max(near, 0.001);
	vec2 edge = smoothstep(vec2(0.42 + blur, 0.30 + blur), vec2(0.42 - blur, 0.30 - blur), abs(at));
	return edge.x * edge.y * step(0.0, near);
}

void vertex() {
	paint = pow(COLOR.rgb, vec3(2.2)) * (1.0 + 0.3 * tone);
	open = COLOR.a;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float inside = 1.0 - smoothstep(0.7, 1.9, max(abs(place.x), abs(place.z)));
	float low = 1.0 - smoothstep(0.5, 4.2, place.y);
	depth_shade = in_pile * low * (0.35 + 0.65 * inside) * (1.0 - lit);
	shaded = hush * in_pile * (1.0 - lit);
	VERTEX *= 1.0 + lit * (0.02 + 0.012 * sin(TIME * 3.5));
#ifdef IN_FRONT
	// Squeezed into the space right before the player's eyes, so nothing in the pile can hide
	// it, while the pieces still cover one another in the right order.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (!IN_SHADOW_PASS) {
		POSITION.z = POSITION.w * 0.5 + POSITION.z * 4.0;
	}
#endif
}

void fragment() {
	float glass = UV.x;
	float cloth = UV.y;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);
	vec3 upright = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;

	// Corners go to a deeper shade of the same paint, never to grey.
	float corner = smoothstep(0.15, 0.95, open);
	vec3 colour = mix(paint * paint * 0.55 + paint * 0.06, paint, corner);
	colour *= 1.0 - depth_shade * 0.42;

	// Waiting pieces turn dusky, as if the lamps missed them, but keep enough paint to tell their kind.
	// Pieces that can be tapped are richer than the plain paint.
	float grey = dot(colour, GREY);
	vec3 quiet = mix(vec3(grey), colour, 0.68) * vec3(0.125, 0.112, 0.155);
	// Deep paints, such as blue and pink, need the most help to look lit inside the hold.
	float deep = in_pile * (1.0 - smoothstep(0.03, 0.45, grey));
	vec3 rich = max(mix(vec3(grey), colour, 1.0 + 0.12 * deep), vec3(0.0)) * (1.04 + 0.22 * deep);
	// White things under the spotlight are held back a little, so that they keep their shape.
	rich *= 1.0 - 0.18 * lit * (1.0 - deep);
	colour = mix(rich, quiet, dull);
	// Out of the spotlight, everything sinks into deep violet with only a hint of its paint.
	vec3 shade = mix(vec3(grey), colour, 0.75) * vec3(0.040, 0.028, 0.066) + vec3(0.004, 0.001, 0.014);
	vec3 shade_dull = mix(vec3(grey), colour, 0.85) * vec3(0.28, 0.21, 0.40) + vec3(0.004, 0.001, 0.014);
	colour = mix(colour, mix(shade, shade_dull, dull), shaded);
	float quietness = max(dull, shaded);

	ALBEDO = colour;
	ROUGHNESS = mix(mix(0.34, 0.75, cloth), 0.06, glass);
	SPECULAR = mix(0.5, 0.25, cloth);
	METALLIC = 0.0;
	AO = open;
	AO_LIGHT_AFFECT = 0.35;

	float gloss = mix(mix(1.0, 0.22, cloth), 2.6, glass) * mix(1.0, 0.30, dull) * mix(1.0, 0.25, shaded);
	float shine = window(reflect(-VIEW, NORMAL), mix(0.12, 0.03, glass)) * corner;
	vec3 glint = vec3(0.92, 0.96, 1.0) * shine * gloss * 0.16;

	// Light from the violet space behind catches the edges.
	vec3 edge_light = mix(vec3(0.30, 0.36, 0.95), vec3(0.62, 0.78, 1.0), clamp(upright.y * 0.5 + 0.5, 0.0, 1.0));
	vec3 edge = (edge_light * 0.30 * (1.0 - grey * 0.8) + colour * mix(0.7, 1.4, cloth)) * rim * corner * mix(1.0, 0.40, dull) * mix(1.0, 0.22, shaded);

	// A slow band of light passes over everything that can be tapped.
	float ready = 1.0 - quietness;
	float along = fract(dot(place, vec3(0.10, 0.13, -0.06)) - TIME * 0.16);
	float band = smoothstep(0.0, 0.07, along) * smoothstep(0.17, 0.07, along);
	vec3 sheen = colour * 0.45 * band * ready * in_pile * corner;

	float pulse = 0.9 + 0.1 * sin(TIME * 3.5);
	vec3 own_light = colour * (mix(0.07, 0.42, deep) * ready + mix(0.02, 0.30, deep) * lit * pulse);
	EMISSION = glint + edge + sheen + own_light;
	EMISSION = mix(EMISSION, paint * 2.2 + vec3(0.9), heat);
}

void light() {
	float glass = UV.x;
	float cloth = UV.y;
	float facing = dot(NORMAL, LIGHT);
	// Glass and water are too dark to need shadows, and look cleaner without them.
	// The spotlight reaches the held group however deep it lies.
	float reached = mix(ATTENUATION, 1.0, max(glass * 0.8, lit * 0.75));
	float straight = clamp(facing, 0.0, 1.0);
	// Thin plastic lets a little light through, which warms the edge of the shade.
	vec3 warmth = mix(vec3(1.0), normalize(ALBEDO + 0.02) * 1.6, 0.6 * (1.0 - straight));
	vec3 body = warmth * mix(straight, smoothstep(0.0, 1.0, straight), 0.5);
	DIFFUSE_LIGHT += body * reached * LIGHT_COLOR / PI;

	vec3 middle = normalize(VIEW + LIGHT);
	float close = clamp(dot(NORMAL, middle), 0.0, 1.0);
	float broad = pow(close, mix(26.0, 9.0, cloth)) * mix(0.10, 0.05, cloth);
	float coat = pow(close, mix(320.0, 900.0, glass)) * mix(0.9, 2.2, glass) * (1.0 - cloth * 0.92);
	SPECULAR_LIGHT += (broad + coat) * mix(1.0, 0.3, dull) * mix(1.0, 0.25, shaded)
		* smoothstep(0.0, 0.15, facing)
		* reached * LIGHT_COLOR / PI;
}
