shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// A room or the hull: one picture fading into the next. Light is 1 for a picture just as it was drawn.
uniform sampler2D before : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D after : source_color, filter_linear_mipmap, repeat_disable;
uniform float light_before = 1.0;
uniform float light_after = 1.0;
uniform float fade = 1.0;

// Brighter than 1 lifts the dark parts most, so nothing burns out.
vec3 lit(vec3 colour, float light) {
	return light < 1.0 ? colour * light : 1.0 - pow(1.0 - colour, vec3(light));
}

void fragment() {
	vec4 old = texture(before, UV);
	vec4 fresh = texture(after, UV);
	ALBEDO = mix(lit(old.rgb, light_before), lit(fresh.rgb, light_after), fade);
	ALPHA = mix(old.a, fresh.a, fade);
}
