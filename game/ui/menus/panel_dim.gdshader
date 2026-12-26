shader_type canvas_item;
// Blurs and darkens whatever is behind a menu.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(0.055, 0.07, 0.17);

void fragment() {
	float blur = 3.4 * amount;
	vec2 spread = SCREEN_PIXEL_SIZE * 7.0 * amount;
	vec3 behind = textureLod(screen, SCREEN_UV, blur).rgb * 2.0;
	behind += textureLod(screen, SCREEN_UV + spread, blur).rgb;
	behind += textureLod(screen, SCREEN_UV - spread, blur).rgb;
	behind += textureLod(screen, SCREEN_UV + spread * vec2(1.0, -1.0), blur).rgb;
	behind += textureLod(screen, SCREEN_UV - spread * vec2(1.0, -1.0), blur).rgb;
	behind /= 6.0;
	float cover = mix(0.42, 0.72, smoothstep(0.2, 0.75, length(UV - 0.5)));
	COLOR = vec4(mix(behind, tint, cover * amount), 1.0);
}
