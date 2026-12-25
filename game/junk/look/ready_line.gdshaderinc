// The pale line around a group that can be tapped: a slightly fatter, inside-out copy of each
// piece, drawn only outside the marks of its own kind, so one line goes round the whole group.
// It is so bright that the picture's bloom spreads a soft glow around it, which costs nothing.

render_mode unshaded, cull_front, skip_vertex_transform, fog_disabled, shadows_disabled;

// The same number as in the toy paint. The line grows as the piece lights up.
instance uniform float dull : hint_range(0.0, 1.0), instance_index(0) = 0.0;
// 1 while another group is held.
uniform float hush : hint_range(0.0, 1.0) = 0.0;
uniform float thickness = 0.034;
// A bright tint of the paint of its kind.
uniform vec3 tint = vec3(1.0);
uniform float strength = 4.0;

void vertex() {
	vec3 fat = VERTEX * 1.015 + NORMAL * thickness * (1.0 - dull);
	vec3 seen = (MODELVIEW_MATRIX * vec4(fat, 1.0)).xyz;
	// A little closer to the player, so pieces that touch the group do not cut into the line.
	VERTEX = seen * (1.0 - 0.12 / length(seen));
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// The line itself is too bright to show much colour, but its glow does. It breathes slowly.
	ALBEDO = tint * strength * (0.85 + 0.15 * sin(TIME * 2.0));
	ALPHA = (1.0 - dull) * (1.0 - hush);
}
