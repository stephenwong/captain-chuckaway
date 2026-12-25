shader_type spatial;
// A flat arrow that always turns its face to the player, with stripes flowing to its point.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled, skip_vertex_transform;

uniform vec3 colour : source_color = vec3(1.0);
// Colour between the bright stripes.
uniform vec3 under : source_color = vec3(0.45, 0.6, 1.0);
uniform vec3 outline : source_color = vec3(0.03, 0.04, 0.12);
uniform float reach = 2.0;
// Where the tail starts, measured from the middle of the thing being pulled.
uniform float gap = 0.5;
uniform float grown = 1.0;

const float HALF = 0.5;
const float HEAD = 0.44;
const float NECK = 0.105;
const float TAIL = 0.035;
const float WING = 0.27;
const float ROUND = 0.055;

varying vec2 at;
varying float total;

void vertex() {
	vec3 start = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 along = normalize(MODELVIEW_MATRIX[1].xyz);
	// An arrow that points at the player still needs some length, or it cannot be read.
	float shown = max(length(along.xy), 0.5);
	vec2 way = normalize(along.xy + vec2(0.0001, 0.0));
	total = max(reach * shown * grown, HEAD * 0.4);
	at = vec2(UV.x * 2.0 - 1.0, 0.0) * HALF;
	at.y = mix(-0.15, total + 0.15, UV.y);
	VERTEX = start;
	VERTEX.xy += way * (at.y + gap * shown) + vec2(way.y, -way.x) * at.x;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

// The distance to the edge of an arrow head, with its point at the origin and its base below.
float triangle(vec2 p, vec2 base) {
	p.x = abs(p.x);
	vec2 slope = p - base * clamp(dot(p, base) / dot(base, base), 0.0, 1.0);
	vec2 flat_edge = p - base * vec2(clamp(p.x / base.x, 0.0, 1.0), 1.0);
	vec2 nearest = min(vec2(dot(slope, slope), p.y * base.x - p.x * base.y),
		vec2(dot(flat_edge, flat_edge), base.y - p.y));
	return -sqrt(nearest.x) * sign(nearest.y);
}

void fragment() {
	float x = abs(at.x);
	float neck = total - HEAD;
	float body = at.y / max(neck, 0.05);
	float wide = mix(TAIL, NECK, smoothstep(0.0, 1.0, body));
	float shaft = max(x - wide, max(-at.y, at.y - neck - 0.05));
	float head = triangle(vec2(at.x, total - ROUND * 1.6 - at.y), vec2(WING - ROUND, HEAD - ROUND * 2.6)) - ROUND;
	// The head flows into the shaft, instead of meeting it at a corner.
	float blend = max(0.06 - abs(shaft - head), 0.0) / 0.06;
	float shape = min(shaft, head) - blend * blend * 0.015;
	float soft = fwidth(at.x) + 0.002;
	float inside = 1.0 - smoothstep(-soft, soft, shape);
	float edge = 1.0 - smoothstep(-soft, soft, shape - 0.045);
	float haze = pow(clamp(1.0 - shape / 0.15, 0.0, 1.0), 2.0);

	float flow = fract((at.y + x * 0.9) * 2.6 - TIME * 2.4);
	float stripe = smoothstep(0.0, 0.12, flow) * smoothstep(0.62, 0.5, flow);
	float tip = smoothstep(neck - 0.1, neck + 0.12, at.y);
	vec3 paint = mix(under, colour * 1.3, max(stripe, tip));
	// Lighter along the middle, so the ribbon looks rounded.
	paint *= 0.88 + 0.24 * smoothstep(0.0, -0.09, shape);
	float start = smoothstep(-0.02, 0.35, at.y);
	ALBEDO = mix(mix(colour, outline, edge), paint, inside);
	ALPHA = max(max(inside * mix(0.82, 1.0, max(stripe, tip)), edge * 0.96), haze * 0.3) * mix(0.25, 1.0, start);
}
