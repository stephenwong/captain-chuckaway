shader_type canvas_item;
// A bright streak that slides over the main button now and then.

uniform float button_width = 900.0;
uniform float pause = 2.6;
varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	float streak = mod(TIME, pause) * button_width * 1.5 - 150.0;
	float distance_to_streak = abs(place.x + place.y * 0.5 - streak);
	float strength = smoothstep(75.0, 40.0, distance_to_streak);
	float is_button = smoothstep(0.35, 0.6, max(COLOR.g, COLOR.r));
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), strength * is_button * 0.45);
}
