shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;
// Bright streaks that fly out with a tail, or spiral in to a point.

uniform float age = 0.0;
uniform float life = 0.6;
uniform float amount = 32.0;
uniform float speed = 9.0;
uniform float gravity = 6.0;
uniform float drag = 3.0;
uniform float width = 0.05;
/** How many seconds of its path each tail covers. */
uniform float tail = 0.06;
uniform float lift = 0.2;
/** Above 0 the streaks fall inwards from this far away instead. */
uniform float inward = 0.0;
uniform float swirl = 3.0;
/** 1 swirls flat around an upright line, as water does. 0 swirls around the line of sight. */
uniform float flat_swirl = 0.0;
/** 1 repeats the inward streaks for as long as they are shown. */
uniform float keep_going = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float power = 2.0;
uniform float fade = 1.0;

varying float strength;

vec3 fly(vec3 way, float t, float dice) {
	float slowing = (1.0 - exp(-drag * t)) / drag;
	vec3 at = way * speed * mix(0.25, 1.0, dice) * slowing;
	at.y -= gravity / drag * (t - slowing);
	return at;
}

vec3 fall_in(vec3 way, float part, float dice, vec3 axis) {
	float left = 1.0 - part * part;
	float angle = swirl * part * part;
	vec3 arm = way * inward * mix(0.55, 1.0, dice) * left;
	return arm * cos(angle) + cross(axis, arm) * sin(angle) + axis * dot(axis, arm) * (1.0 - cos(angle));
}

void vertex() {
	vec4 dice = INSTANCE_CUSTOM;
	float other = fract(dice.w * 17.31 + dice.x * 3.7);
	vec3 way = normalize(normalize(dice.xyz * 2.0 - 1.0 + 0.0001) + vec3(0.0, lift, 0.0));
	float own_life = life * mix(0.55, 1.0, other);
	float t = max(age - dice.w * 0.03, 0.0);
	vec3 head;
	vec3 end;
	float part;
	if (inward > 0.0) {
		part = t / own_life;
		part = mix(min(part, 1.0), fract(part + dice.w), keep_going);
		vec3 axis = flat_swirl > 0.5 ? vec3(0.0, 1.0, 0.0) : INV_VIEW_MATRIX[2].xyz;
		head = fall_in(way, part, other, axis);
		end = fall_in(way, max(part - tail, 0.0), other, axis);
		strength = smoothstep(0.0, 0.25, part) * (1.0 - smoothstep(0.85, 1.0, part));
	} else {
		part = t / own_life;
		head = fly(way, t, other);
		end = fly(way, max(t - tail, 0.0), other);
		strength = (1.0 - smoothstep(0.35, 1.0, part)) * (0.75 + 0.25 * sin(t * 60.0 + dice.x * 40.0));
	}
	float shown = step(float(INSTANCE_ID) + 0.5, amount) * step(0.0, age) * step(part, 0.999);
	vec3 a = (MODELVIEW_MATRIX * vec4(end, 1.0)).xyz;
	vec3 b = (MODELVIEW_MATRIX * vec4(head, 1.0)).xyz;
	vec2 line = b.xy - a.xy;
	line = length(line) > 0.0001 ? normalize(line) : vec2(0.0, 1.0);
	float across = width * mix(0.6, 1.4, dice.w) * shown * length(MODEL_MATRIX[0].xyz);
	vec3 at = mix(a, b, UV.y);
	at.xy += vec2(-line.y, line.x) * (UV.x - 0.5) * 2.0 * across + line * (UV.y - 0.5) * 2.0 * across;
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
	strength *= fade;
}

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float along = UV.y * UV.y * (1.0 - smoothstep(0.86, 1.0, UV.y));
	float body = pow(across, 1.6) * along;
	ALBEDO = mix(tint, vec3(1.0), body * body * 0.9) * power;
	ALPHA = clamp(body * strength, 0.0, 1.0);
}
