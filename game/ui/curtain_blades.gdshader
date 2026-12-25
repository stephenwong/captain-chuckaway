shader_type canvas_item;
// Eight blades that turn as they close, like the shutter of a camera.

uniform vec2 size = vec2(1080.0, 1920.0);
// 0 is wide open and 1 is shut.
uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dark : source_color = vec3(0.10, 0.13, 0.29);
uniform vec3 light : source_color = vec3(0.24, 0.30, 0.60);
uniform vec3 cyan : source_color = vec3(0.31, 0.96, 0.90);

const int BLADES = 8;
const float STEP = TAU / float(BLADES);

vec2 facing(float angle) {
	return vec2(cos(angle), sin(angle));
}

// 1 inside a line of this width and 0 outside, with a soft edge.
float band(float at, float from, float to) {
	return smoothstep(from - 1.0, from + 1.0, at) * (1.0 - smoothstep(to - 1.0, to + 1.0, at));
}

// The middle of the hatch, which lights up when it shuts.
vec4 hub(vec2 p) {
	float grow = smoothstep(0.9, 1.0, shut);
	float r = length(p) / max(grow, 0.001);
	float angle = atan(p.y, p.x) - TIME * 3.0;
	vec3 paint = mix(light * 1.25, dark, smoothstep(-150.0, 150.0, p.y / max(grow, 0.001)));
	paint = mix(paint, dark * 0.45, band(r, 92.0, 122.0));
	float chase = pow(fract(angle / TAU), 1.6);
	paint = mix(paint, cyan * (0.35 + chase), band(r, 99.0, 115.0));
	vec3 core = mix(vec3(0.95, 1.0, 1.0), cyan, smoothstep(0.0, 68.0, length(p + vec2(12.0, 16.0))));
	paint = mix(paint, core, 1.0 - smoothstep(68.0, 70.0, r));
	paint += cyan * 0.45 * (1.0 - smoothstep(68.0, 96.0, r)) * smoothstep(68.0, 70.0, r);
	return vec4(paint, 1.0 - smoothstep(149.0, 151.0, r));
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float gap = (1.0 - shut) * length(size) * 0.545;
	float turn = 0.35 - (1.0 - shut) * 1.3;
	float nearest = -10000.0;
	float edge = 0.0;
	float under = 0.0;
	float along = 0.0;
	float shade = 0.0;
	float before = dot(p, facing(turn - STEP)) - gap;
	for (int i = 0; i < BLADES; i++) {
		vec2 out_way = facing(turn + float(i) * STEP);
		float beyond = dot(p, out_way) - gap;
		nearest = max(nearest, beyond);
		if (beyond > 0.0 && before <= 0.0) {
			edge = beyond;
			under = -before;
			along = dot(p, vec2(-out_way.y, out_way.x));
			shade = 0.5 + 0.5 * dot(out_way, vec2(-0.45, -0.89));
		}
		before = beyond;
	}
	if (nearest <= 0.0) {
		// Light spills from the rim into the opening.
		float spill = 0.55 * smoothstep(-46.0, 0.0, nearest) + 0.45 * smoothstep(-1.5, 0.0, nearest);
		COLOR = vec4(cyan, spill * smoothstep(0.0, 0.15, shut));
	} else {
		vec3 paint = mix(dark, light, shade * 0.85);
		paint *= 1.0 - 0.25 * smoothstep(100.0, 900.0, edge);
		paint = mix(paint, paint * 0.45, band(edge, 128.0, 136.0));
		paint = mix(paint, paint * 1.35, band(edge, 136.0, 140.0));
		vec2 bolt = vec2(mod(along, 170.0) - 85.0, edge - 76.0);
		paint *= 1.0 - 0.4 * (1.0 - smoothstep(14.0, 24.0, length(bolt - vec2(0.0, 4.0))));
		paint = mix(paint, light * (1.35 - bolt.y * 0.03), 1.0 - smoothstep(13.0, 15.0, length(bolt)));
		// The blade before this one lies on top and throws a shadow.
		paint *= 1.0 - 0.62 * (1.0 - smoothstep(0.0, 75.0, under));
		paint = mix(paint, light * 1.5, band(edge, 13.0, 21.0));
		// The lit edge is brightest near the opening.
		float lit = mix(1.0, 0.45, smoothstep(gap + 150.0, gap + 1100.0, length(p)));
		paint = mix(paint, cyan * lit, 1.0 - smoothstep(12.0, 14.0, edge));
		// Softens the step from the lit edge to the blade under it.
		paint = mix(paint, cyan * lit, 0.6 * (1.0 - smoothstep(0.0, 1.5, under)));
		COLOR = vec4(paint, 1.0);
	}
	vec4 middle = hub(p);
	COLOR = mix(COLOR, vec4(middle.rgb, 1.0), middle.a);
}
