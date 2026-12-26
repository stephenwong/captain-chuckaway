shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Turns each fan's own part of the picture around its hub.
uniform sampler2D lit : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 whole;
uniform float reach;
uniform float amount = 1.0;
varying float angle;

void vertex() {
	// Each fan has its own speed, and the middle one turns the other way.
	float fan = round(COLOR.r * 255.0);
	angle = mod(TIME * (fan == 1.0 ? -4.4 : 5.6 + fan), TAU);
}

void fragment() {
	mat2 turn = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
	ALBEDO = texture(lit, UV + (turn * UV2 - UV2) * reach / whole).rgb;
	ALPHA = amount * smoothstep(1.0, 0.94, length(UV2));
}
