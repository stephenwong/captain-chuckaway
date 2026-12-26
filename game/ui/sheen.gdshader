shader_type canvas_item;
// A wet highlight on the top half of a button, with a stripe of light that crosses it.

uniform vec2 size = vec2(700.0, 230.0);
uniform float radius = 56.0;
uniform float every = 4.0;

float inside(vec2 at, vec2 middle, vec2 half_size, float corner) {
	vec2 away = abs(at - middle) - half_size + corner;
	float edge = length(max(away, vec2(0.0))) + min(max(away.x, away.y), 0.0) - corner;
	return clamp(0.5 - edge, 0.0, 1.0);
}

void fragment() {
	vec2 at = UV * size;
	float whole = inside(at, size * 0.5, size * 0.5, radius);
	vec2 patch_size = vec2(size.x * 0.5 - 16.0, size.y * 0.2);
	float gloss = inside(at, vec2(size.x * 0.5, patch_size.y + 13.0), patch_size, patch_size.y);
	float stripe = fract(TIME / every) * every * size.x * 1.6 - size.x * 0.4;
	float light = smoothstep(70.0, 0.0, abs(at.x + at.y * 0.5 - stripe));
	float amount = gloss * mix(0.42, 0.1, clamp(at.y / (patch_size.y * 2.0), 0.0, 1.0)) + light * 0.45;
	COLOR = vec4(1.0, 1.0, 1.0, amount * whole);
}
