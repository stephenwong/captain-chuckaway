shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
// An old telly: a bright bar rolls down it, and now and then the picture tears.
uniform sampler2D lit : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 whole;
uniform float amount = 1.0;
uniform vec3 glow : source_color = vec3(0.35, 0.8, 1.0);

float dots(vec2 at) {
	return fract(sin(dot(at, vec2(41.3, 289.1))) * 4375.5);
}

void fragment() {
	vec2 at = UV * whole;
	// The screen leans a little. From its middle, in pixels.
	vec2 off = at - vec2(944.0, 395.0);
	off.y -= off.x * 0.08;
	vec2 away = abs(off) - vec2(77.0, 59.0) + 22.0;
	float outside = length(max(away, 0.0)) + min(max(away.x, away.y), 0.0) - 22.0;
	float screen = smoothstep(0.0, -5.0, outside);

	float time = mod(TIME, 600.0);
	float beat = 0.5 + 0.28 * sin(time * 9.0) * sin(time * 2.7) + 0.22 * sin(time * 5.1);
	float tear = smoothstep(0.9, 0.96, sin(time * 0.9)) * step(0.35, dots(vec2(floor(time * 12.0), 1.0)));
	float line = floor(off.y / 5.0);
	float slip = (dots(vec2(line, floor(time * 14.0))) - 0.5) * 16.0 * tear + sin(off.y * 0.16 + time * 5.0) * 0.6;
	float bar = smoothstep(0.16, 0.0, abs(fract(off.y / 130.0 - time * 0.23) - 0.5));
	// Near the edge there is nothing to slip in from the side.
	slip *= smoothstep(-2.0, -18.0, outside);
	vec3 picture = texture(lit, UV + vec2(slip, 0.0) / whole).rgb;
	picture *= 0.86 + 0.24 * beat + 0.28 * bar;
	picture += (dots(floor(at / 2.0) + floor(time * 20.0)) - 0.4) * (0.025 + 0.22 * tear);

	float edge = smoothstep(1.0, 0.7, max(abs(UV2.x), abs(UV2.y)));
	vec3 spill = glow * (0.05 + 0.17 * beat) * exp(-max(outside, 0.0) / 26.0) * edge;
	ALBEDO = mix(spill, max(picture, 0.0), screen) * amount;
	ALPHA = screen * amount;
}
