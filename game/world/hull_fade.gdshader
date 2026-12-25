shader_type spatial;
render_mode depth_draw_always;
// Walls that melt away when they are between the player and the pile.
#include "hull.gdshaderinc"
instance uniform float solid = 1.0;
// A docking door in this wall: middle across and up, then half its width and height. No door if 0.
instance uniform vec4 door = vec4(0.0);

float door_edge(vec3 at) {
	vec2 away = abs(vec2(at.z, at.y) - door.xy) - door.zw + 0.3;
	return length(max(away, 0.0)) + min(max(away.x, away.y), 0.0) - 0.3;
}

void fragment() {
	vec3 albedo;
	vec3 light;
	paint_hull(COLOR, NORMAL, VIEW, albedo, light);
	if (door.z > 0.0) {
		float edge = door_edge(place);
		if (edge < 0.0) {
			discard;
		}
		float trim = 1.0 - smoothstep(0.07, 0.085, edge);
		albedo = mix(albedo, vec3(0.16, 0.18, 0.34), trim);
	}
	ALBEDO = albedo;
	EMISSION = light;
	ROUGHNESS = 0.42;
	SPECULAR = 0.55;
	ALPHA = solid;
}
