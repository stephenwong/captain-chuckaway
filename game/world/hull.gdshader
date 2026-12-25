shader_type spatial;
// Solid parts of the hold.
#include "hull.gdshaderinc"

void fragment() {
	vec3 albedo;
	vec3 light;
	paint_hull(COLOR, NORMAL, VIEW, albedo, light);
	ALBEDO = albedo;
	EMISSION = light;
	ROUGHNESS = 0.42;
	SPECULAR = 0.55;
}
