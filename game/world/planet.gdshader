shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// A far-off world, lit from one side, with soft bands of cloud and a bright rim of air.
uniform sampler3D clouds : repeat_enable, filter_linear;
uniform vec3 dark : source_color;
uniform vec3 base : source_color;
uniform vec3 light : source_color;
uniform vec3 air : source_color;
uniform vec3 sun = vec3(-0.6, 0.6, 0.3);
uniform float bands = 1.0;
uniform float ring_shade = 0.0;
uniform float strength = 0.72;
varying vec3 spot;
varying vec3 facing;
varying vec3 place;

void vertex() {
	spot = normalize(VERTEX);
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 out_dir = normalize(facing);
	vec3 view = normalize(CAMERA_POSITION_WORLD - place);
	float swirl = texture(clouds, spot * vec3(0.55, 0.9, 0.55)).r - 0.5;
	float detail = texture(clouds, spot * vec3(1.3, 3.4, 1.3) + swirl * 0.4).r - 0.5;
	float belt = 0.5 + 0.5 * sin(spot.y * 11.0 + swirl * 5.0 + detail * 2.4);
	float land = smoothstep(-0.16, 0.2, swirl + detail * 0.3);
	float pattern = mix(land, belt, bands);
	vec3 ground = mix(base, light, pattern * 0.7 + detail * 0.3);
	float day = dot(out_dir, normalize(sun));
	float lit = smoothstep(-0.18, 0.85, day);
	// The ring's shadow falls as a soft dark belt.
	lit *= 1.0 - ring_shade * 0.45 * exp(-pow((spot.y - 0.16) * 11.0, 2.0));
	float edge = 1.0 - clamp(dot(out_dir, view), 0.0, 1.0);
	vec3 colour = mix(dark, ground, lit);
	colour += air * pow(edge, 3.2) * (0.10 + 1.0 * smoothstep(-0.25, 0.7, day));
	ALBEDO = colour * strength;
}
