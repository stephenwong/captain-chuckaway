shader_type spatial;
// Polished gold. It carries its own small studio of lights to mirror, so it gleams in any scene.
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://game/heroes/studio.gdshaderinc"
#include "res://game/heroes/nearer.gdshaderinc"

uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.12);

void fragment() {
	vec3 bounce = reflect(-VIEW, NORMAL);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = gold;
	METALLIC = 0.85;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	// A band of light sweeps over it every few seconds.
	float sweep = fract(TIME * 0.28) * 5.0 - 1.4;
	float glint = smoothstep(0.16, 0.0, abs(VERTEX.x + VERTEX.y * 0.6 - (NODE_POSITION_VIEW.x + NODE_POSITION_VIEW.y * 0.6) - sweep));
	vec3 tint = mix(gold, vec3(1.0, 0.93, 0.7), edge);
	EMISSION = studio(bounce) * tint * 0.72 + vec3(1.0, 0.85, 0.5) * glint * 0.7 + gold * edge * 0.35;
}
