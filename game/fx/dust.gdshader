shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Little rings of dust. Each spot holds a place and the time something landed there.

uniform vec4 spots[6];
uniform float clock = 0.0;
uniform float life = 0.5;
uniform int each = 6;
uniform vec3 tint : source_color = vec3(0.7, 0.72, 0.9);

varying float part;

void vertex() {
	vec4 dice = INSTANCE_CUSTOM;
	int spot = INSTANCE_ID / each;
	float shown = step(float(spot), 5.5);
	vec4 place = spots[min(spot, 5)];
	float t = clock - place.w;
	part = clamp(t / (life * mix(0.7, 1.0, dice.w)), 0.0, 1.0);
	shown *= step(part, 0.999);
	float angle = (float(INSTANCE_ID % each) + dice.x) / float(each) * 6.283;
	float out_by = 0.3 + 0.7 * (1.0 - pow(1.0 - part, 3.0));
	vec3 at = place.xyz + vec3(cos(angle) * out_by, -0.25 + part * 0.25, sin(angle) * out_by);
	VERTEX = VERTEX * mix(0.32, 0.6, dice.y) * (0.6 + 0.7 * part) * shown + at;
	// Drawn a little nearer than it is, or the junk that landed would hide it.
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 there = PROJECTION_MATRIX * seen;
	vec4 front = PROJECTION_MATRIX * (seen + vec4(0.0, 0.0, 0.7, 0.0));
	there.z = front.z / front.w * there.w;
	POSITION = there;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint * (0.7 + 0.3 * facing);
	ALPHA = smoothstep(0.1, 0.9, facing) * 0.55 * (1.0 - part);
}
