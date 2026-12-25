shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Tumbling toy bits. Where a bit is depends only on its age, so nothing is worked out on the processor.

uniform float age = 0.0;
uniform float life = 1.0;
uniform float amount = 32.0;
uniform float speed = 6.0;
uniform float gravity = 12.0;
uniform float drag = 1.5;
uniform float size = 1.0;
uniform float spin = 9.0;
/** Leans the burst upwards. */
uniform float lift = 0.35;
/** Drifts from side to side, for feathers and paper. */
uniform float sway = 0.0;
/** How far from the middle the bits begin. */
uniform float start = 0.2;
/** 1 points each bit along its path, for water. */
uniform float along = 0.0;
/** Bits win against junk this many metres in front of them, so a deep burst still shows. */
uniform float nearer = 1.6;
uniform float glow = 0.35;
uniform float roughness = 0.35;
uniform vec3 shade_a : source_color = vec3(1.0);
uniform vec3 shade_b : source_color = vec3(1.0);
uniform vec3 shade_c : source_color = vec3(1.0);
uniform float many_colours = 0.0;

varying vec3 paint;

mat3 turn(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 t = axis * (1.0 - c);
	return mat3(
		vec3(t.x * axis.x + c, t.x * axis.y + s * axis.z, t.x * axis.z - s * axis.y),
		vec3(t.x * axis.y - s * axis.z, t.y * axis.y + c, t.y * axis.z + s * axis.x),
		vec3(t.x * axis.z + s * axis.y, t.y * axis.z - s * axis.x, t.z * axis.z + c));
}

vec3 rainbow(float dice) {
	vec3 mix_of[6] = {vec3(1.0, 0.32, 0.014), vec3(0.025, 0.15, 1.0), vec3(1.0, 0.13, 0.22),
		vec3(0.02, 0.42, 0.12), vec3(0.08, 0.8, 0.85), vec3(0.95, 0.88, 0.75)};
	return mix_of[int(dice * 5.99)];
}

void vertex() {
	vec4 dice = INSTANCE_CUSTOM;
	float other = fract(dice.w * 17.31 + dice.x * 3.7);
	float third = fract(dice.w * 53.7 + dice.y * 9.1);
	float own_life = life * mix(0.6, 1.0, other);
	float t = max(age, 0.0);
	vec3 way = normalize(normalize(dice.xyz * 2.0 - 1.0 + 0.0001) + vec3(0.0, lift, 0.0));
	float slowing = (1.0 - exp(-drag * t)) / drag;
	vec3 at = way * (start * third + speed * mix(0.3, 1.0, third) * slowing);
	at.y -= gravity / drag * (t - slowing);
	at.xz += sway * sin(t * mix(3.0, 6.0, other) + dice.xz * 6.28) * min(t, 1.0);
	float grown = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.7, 1.0, t / own_life));
	float big = size * mix(0.55, 1.25, dice.w) * grown * step(float(INSTANCE_ID) + 0.5, amount) * step(0.0, age);
	vec3 axis = normalize(dice.zxy * 2.0 - 1.0 + 0.001);
	mat3 pose = turn(axis, dice.w * 40.0 + spin * mix(0.4, 1.0, other) * t);
	if (along > 0.5) {
		vec3 pace = way * speed * exp(-drag * t) - vec3(0.0, gravity * slowing, 0.0);
		vec3 up = normalize(pace + 0.0001);
		vec3 right = normalize(cross(up, vec3(0.31, 0.2, 0.93)));
		pose = mat3(right, up * (1.0 + length(pace) * 0.14), cross(right, up));
	}
	NORMAL = normalize(pose * NORMAL);
	VERTEX = pose * (VERTEX * big) + at;
	paint = third < 0.4 ? shade_a : (third < 0.75 ? shade_b : shade_c);
	paint = mix(paint, rainbow(fract(dice.x * 7.7 + dice.w * 5.0)), many_colours);
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 place = PROJECTION_MATRIX * seen;
	vec4 front = PROJECTION_MATRIX * (seen + vec4(0.0, 0.0, nearer, 0.0));
	place.z = front.z / front.w * place.w;
	POSITION = place;
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = roughness;
	SPECULAR = 0.6;
	EMISSION = paint * glow;
}
