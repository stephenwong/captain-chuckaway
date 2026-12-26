shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// Bulbs that take turns to go out. A bulb goes out by showing the picture from before it was lit.
uniform sampler2D unlit : source_color, filter_linear_mipmap, repeat_disable;
uniform float amount = 1.0;
varying float turn;

void vertex() {
	turn = round(COLOR.r * 255.0) / 3.0;
}

void fragment() {
	// Each third of the bulbs is out for a third of the time, so the dark ones run along the row.
	float beat = fract(TIME * 0.55 - turn);
	float out_now = smoothstep(0.0, 0.09, beat) * smoothstep(0.42, 0.28, beat);
	ALBEDO = texture(unlit, UV).rgb;
	ALPHA = amount * out_now * 0.92 * smoothstep(1.0, 0.55, length(UV2));
}
