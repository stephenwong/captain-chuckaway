shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Bends the finished picture: light curves around small black holes, and shockwaves ripple through it.
// Lengths are measured in screen widths.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
/** Middle of each hole, its size, and how far it has spun. */
uniform vec4 holes[4];
/** How far out each wave is, how wide, how strong, and how bright the hole's disc is. */
uniform vec4 waves[4];
uniform vec4 tints[4] : source_color;
uniform float tall = 2.0;
/** Splits the colours and smears the picture away from a point. */
uniform float smear = 0.0;
uniform vec2 smear_from = vec2(0.5, 1.0);

/** The glowing disc around a hole, and how much of the picture it hides. p is in hole sizes. */
vec4 disc(vec2 p, vec3 tint, float spun) {
	float r = length(p);
	vec2 lean = vec2(p.x * 0.94 + p.y * 0.34, p.y * 0.94 - p.x * 0.34);
	vec2 q = vec2(lean.x, lean.y / 0.3);
	float far = length(q);
	float around = atan(q.y, q.x);
	float streaks = 0.65 + 0.35 * sin(around * 3.0 + far * 5.0 - spun) * sin(around * 5.0 - far * 7.0 - spun * 1.6);
	float band = smoothstep(1.15, 1.7, far) * smoothstep(4.0, 1.8, far) * streaks;
	float in_front = max(smoothstep(-0.05, 0.1, lean.y), smoothstep(0.98, 1.06, r));
	float halo = exp(-pow((r - 1.32) / 0.2, 2.0)) * (0.75 + 0.35 * sin(around * 2.0 - spun));
	float rim = exp(-pow((r - 1.07) / 0.05, 2.0));
	float side = 1.0 + 0.45 * lean.x / max(r, 0.6);
	float hot = band * in_front * side * 0.95 + halo * 0.6 * side + rim * 1.7;
	vec3 colour = mix(tint * 1.2, vec3(1.0), clamp(hot * hot * 0.2 - 0.1, 0.0, 0.85)) * min(hot, 1.6);
	colour += tint * 0.3 * exp(-max(r - 1.0, 0.0) * 1.3) * step(1.0, r);
	return vec4(colour, smoothstep(1.03, 0.97, r));
}

void fragment() {
	vec2 p = vec2(SCREEN_UV.x, SCREEN_UV.y * tall);
	vec2 bend = vec2(0.0);
	float split = 0.0;
	vec3 light = vec3(0.0);
	float dark = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 d = p - holes[i].xy;
		float r = length(d) + 0.0001;
		vec2 way = d / r;
		float hole = holes[i].z;
		if (hole > 0.001 && r < hole * 9.0) {
			float near = 1.0 - smoothstep(3.0, 9.0, r / hole);
			float pull = min(3.4 * hole * hole / r, r * 1.7) * near;
			float drag_round = 1.1 * near * hole * hole / (r + hole);
			bend += -way * pull + vec2(-way.y, way.x) * drag_round;
			vec4 seen = disc(d / hole, tints[i].rgb, holes[i].w);
			light += seen.rgb * waves[i].w * (1.0 - smoothstep(4.0, 8.0, r / hole));
			dark = max(dark, seen.a);
		}
		if (waves[i].z > 0.0001) {
			float off = (r - waves[i].x) / waves[i].y;
			float push = off * exp(-off * off) * waves[i].z;
			bend += way * push;
			split += abs(push) * 0.35;
			light += tints[i].rgb * exp(-off * off * 3.0) * waves[i].z * 2.0;
		}
	}
	vec2 from = p - smear_from;
	vec2 fan = from * smear;
	vec2 red = (p + bend * (1.0 + split * 6.0) + fan) / vec2(1.0, tall);
	vec2 green = (p + bend) / vec2(1.0, tall);
	vec2 blue = (p + bend * (1.0 - split * 6.0) - fan) / vec2(1.0, tall);
	vec3 colour = vec3(texture(screen, red).r, texture(screen, green).g, texture(screen, blue).b);
	if (smear > 0.002) {
		// Uneven steps hide the copies that a smear is made of.
		float uneven = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
		vec3 smeared = vec3(0.0);
		for (int i = 0; i < 10; i++) {
			float along = (float(i) + uneven) / 10.0;
			smeared += texture(screen, (p + bend - fan * along * 4.0) / vec2(1.0, tall)).rgb;
		}
		colour = mix(colour, smeared / 10.0, smoothstep(0.002, 0.02, smear) * 0.8);
	}
	COLOR = vec4(colour * (1.0 - dark) + light, 1.0);
}
