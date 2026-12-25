shader_type canvas_item;
// Rounds the corners of a picture and darkens its edge, so it looks set into the card.

uniform vec2 size = vec2(800.0, 600.0);
uniform float radius = 44.0;

void fragment() {
	vec2 p = abs((UV - 0.5) * size) - size * 0.5 + radius;
	float away = length(max(p, 0.0)) + min(max(p.x, p.y), 0.0) - radius;
	COLOR.rgb *= 1.0 - 0.45 * smoothstep(-34.0, 0.0, away);
	COLOR.a *= 1.0 - smoothstep(-1.5, 0.0, away);
}
