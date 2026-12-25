shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Round puffs of smoke, dust or fire that swell, drift and thin out.

uniform float age = 0.0;
uniform float life = 0.8;
uniform float amount = 12.0;
uniform float speed = 3.0;
uniform float drag = 5.0;
uniform float rise = 0.6;
uniform float size = 0.5;
/** 1 spreads the puffs flat along the floor. */
uniform float flat_out = 0.0;
uniform float start = 0.1;
uniform float nearer = 1.2;
uniform float strength = 0.6;
uniform vec3 young : source_color = vec3(1.0);
uniform vec3 old : source_color = vec3(0.6);
uniform float power = 1.0;

varying float part;
varying float shown;
varying vec3 lump;

void vertex() {
	vec4 dice = INSTANCE_CUSTOM;
	float other = fract(dice.w * 17.31 + dice.x * 3.7);
	float t = max(age - dice.w * 0.05, 0.0);
	part = clamp(t / (life * mix(0.55, 1.0, other)), 0.0, 1.0);
	vec3 way = normalize(dice.xyz * 2.0 - 1.0 + 0.0001);
	way.y = mix(way.y, abs(way.y) * 0.15, flat_out);
	vec3 at = way * (start + speed * mix(0.4, 1.0, other) * (1.0 - exp(-drag * t)) / drag);
	at.y += rise * t * mix(0.4, 1.0, dice.x);
	float grown = (0.35 + 0.65 * (1.0 - exp(-t * 14.0))) * (1.0 - part * part * 0.55);
	shown = step(float(INSTANCE_ID) + 0.5, amount) * step(0.0, age) * step(part, 0.999);
	lump = VERTEX * 5.0 + dice.xyz * 20.0;
	VERTEX = VERTEX * size * mix(0.55, 1.2, dice.w) * grown * shown + at;
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 place = PROJECTION_MATRIX * seen;
	vec4 front = PROJECTION_MATRIX * (seen + vec4(0.0, 0.0, nearer, 0.0));
	place.z = front.z / front.w * place.w;
	POSITION = place;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float lit = 0.62 + 0.38 * dot(NORMAL, up);
	ALBEDO = mix(young, old, smoothstep(0.0, 0.7, part)) * lit * power;
	// Lumps eat into each puff as it ages, so it breaks up rather than fading like a ball.
	float lumps = 0.5 + 0.5 * sin(lump.x + sin(lump.y * 1.7)) * sin(lump.y + sin(lump.z * 1.4)) * sin(lump.z * 1.2);
	float body = smoothstep(part * 0.9, part * 0.9 + 0.75, facing * (0.65 + 0.6 * lumps));
	ALPHA = clamp(body * strength * (1.0 - smoothstep(0.5, 1.0, part)), 0.0, 1.0);
}
