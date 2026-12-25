shader_type canvas_item;
// Lights letters from above: paler at the top, richer at the bottom. Dark outlines stay dark.

uniform float letter_size = 150.0;
varying float height;

void vertex() {
	height = clamp(VERTEX.y / letter_size + 0.5, 0.0, 1.0);
}

void fragment() {
	float brightness = dot(COLOR.rgb, vec3(0.3, 0.6, 0.1));
	float is_face = smoothstep(0.2, 0.4, brightness);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), is_face * 0.65 * (1.0 - smoothstep(0.2, 0.55, height)));
	COLOR.rgb = mix(COLOR.rgb, pow(COLOR.rgb, vec3(2.4)), is_face * smoothstep(0.45, 0.9, height));
}
