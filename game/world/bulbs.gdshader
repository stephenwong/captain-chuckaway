shader_type spatial;
render_mode shadows_disabled;
// Christmas lights. A gentle wave of brightness runs round the string.
varying float shine;

void vertex() {
	float wave = 0.5 + 0.5 * sin(TIME * 2.2 - INSTANCE_CUSTOM.x * 6.2831);
	shine = mix(0.45, 1.6, wave * wave);
}

void fragment() {
	vec3 colour = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = colour * 0.5;
	ROUGHNESS = 0.2;
	float middle = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = (colour + vec3(0.07) * middle) * shine;
}
