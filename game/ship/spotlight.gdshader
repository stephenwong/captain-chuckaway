shader_type canvas_item;
// Darkens everything around the room in close-up, so the eye goes to it and the buttons stand out.
uniform vec2 screen = vec2(1080.0, 1920.0);
// The room's left, top, right and bottom edges, in pixels.
uniform vec4 room = vec4(0.0);
uniform vec4 shade : source_color = vec4(0.035, 0.03, 0.13, 0.78);

void fragment() {
	vec2 at = UV * screen;
	vec2 away = max(max(room.xy - at, at - room.zw), 0.0);
	COLOR = vec4(shade.rgb, shade.a * smoothstep(0.0, 110.0, length(away)));
}
