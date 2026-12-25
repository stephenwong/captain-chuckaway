shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Lost junk and rocks that tumble slowly, tinted by the sky so that they look far away.
uniform vec3 dark : source_color;
uniform vec3 light : source_color;
uniform vec3 air : source_color;
uniform vec3 sun = vec3(-0.5, 0.7, 0.35);
varying vec3 facing;
varying vec3 paint;
varying vec3 place;

void vertex() {
	vec3 axis = normalize(INSTANCE_CUSTOM.xyz - 0.5);
	float turn = TIME * (0.06 + 0.16 * INSTANCE_CUSTOM.w) + INSTANCE_CUSTOM.w * 40.0;
	float c = cos(turn);
	float s = sin(turn);
	VERTEX = VERTEX * c + cross(axis, VERTEX) * s + axis * dot(axis, VERTEX) * (1.0 - c);
	NORMAL = NORMAL * c + cross(axis, NORMAL) * s + axis * dot(axis, NORMAL) * (1.0 - c);
	facing = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = COLOR.rgb;
}

void fragment() {
	vec3 out_dir = normalize(facing);
	float lit = smoothstep(-0.25, 1.0, dot(out_dir, normalize(sun)));
	float edge = 1.0 - clamp(dot(out_dir, normalize(CAMERA_POSITION_WORLD - place)), 0.0, 1.0);
	ALBEDO = mix(dark, light * paint, lit) + air * pow(edge, 3.0) * 0.35;
}
