// Painted toy metal. The colour's fourth part marks lamps, which glow instead.
uniform vec3 edge_colour : source_color = vec3(0.55, 0.62, 1.0);
uniform float lamp_power = 1.0;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void paint_hull(vec4 paint, vec3 normal, vec3 view, out vec3 albedo, out vec3 light) {
	vec3 colour = pow(paint.rgb, vec3(2.2));
	float edge = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 3.0);
	// A little lighter towards the rim, so tall walls do not look flat.
	albedo = colour * mix(0.8, 1.2, clamp(place.y / 6.0, 0.0, 1.0)) * (1.0 - paint.a);
	light = colour * paint.a * lamp_power + edge_colour * edge * 0.10 * (1.0 - paint.a);
}
