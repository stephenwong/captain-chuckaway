shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
// A plain hull with the rooms cut out of it. It stands in until the picture of the hull exists.
uniform vec4 rooms[5];
uniform float light_before = 1.0;
uniform float light_after = 1.0;
uniform float fade = 1.0;
uniform vec3 paint : source_color = vec3(0.07, 0.6, 0.6);
uniform vec3 trim : source_color = vec3(1.0, 0.9, 0.75);
varying vec2 at;

// How far a spot is outside a box with round corners. Below 0 is inside.
float outside(vec2 spot, vec2 middle, vec2 half_size, float corner) {
	vec2 away = abs(spot - middle) - half_size + corner;
	return length(max(away, 0.0)) + min(max(away.x, away.y), 0.0) - corner;
}

void vertex() {
	at = VERTEX.xy;
}

void fragment() {
	// The body gets narrower towards the top.
	float narrow = 0.75 * smoothstep(3.6, 7.2, at.y);
	float body = outside(vec2(at.x * 3.0 / (3.0 - narrow), at.y), vec2(0.0, 3.4), vec2(3.0, 3.6), 0.7);
	float room = 9.0;
	for (int i = 0; i < 5; i++) {
		room = min(room, outside(at, rooms[i].xy + rooms[i].zw * 0.5, rooms[i].zw * 0.5, 0.12));
	}
	float soft = fwidth(at.y);
	vec3 colour = paint * (0.75 + 0.35 * smoothstep(-0.02, -0.16, body));
	colour = mix(trim, colour, smoothstep(0.045 - soft, 0.045, room));
	ALBEDO = colour * mix(light_before, light_after, fade);
	ALPHA = smoothstep(soft, 0.0, body) * smoothstep(0.0, soft, room);
}
