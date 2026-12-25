shader_type spatial;
// A soft glow that always faces the player, with optional turning rays.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled;

uniform vec3 colour : source_color = vec3(0.12, 0.86, 1.0);
uniform float strength = 0.4;
uniform float rays = 0.0;
// The glow is full from the hole outwards, and gone inside the clear part. 1 is the edge of the square.
uniform float hole = 0.55;
uniform float clear = 0.34;

void vertex() {
	vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	middle.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * middle;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float fade = clamp((1.0 - far) / (1.0 - hole), 0.0, 1.0);
	float glow = fade * fade * smoothstep(clear, hole, far);
	float streak = pow(0.5 + 0.5 * sin(turn * 7.0 + TIME * 0.5), 3.0)
		+ 0.6 * pow(0.5 + 0.5 * sin(turn * 11.0 - TIME * 0.8), 4.0);
	glow *= mix(1.0, streak, rays);
	ALBEDO = colour * glow * strength * (0.88 + 0.12 * sin(TIME * 2.6));
}
