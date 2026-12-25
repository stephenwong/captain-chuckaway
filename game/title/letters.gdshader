shader_type spatial;
// Paints a title letter. UV.x says which layer this is (face, dark line, outer rim) and
// UV.y is the height up the letter.

uniform vec3 face_top : source_color = vec3(1.0, 0.75, 0.2);
uniform vec3 face_bottom : source_color = vec3(1.0, 0.36, 0.12);
uniform vec3 line : source_color = vec3(0.09, 0.03, 0.2);
uniform vec3 rim_top : source_color = vec3(0.5, 0.2, 1.0);
uniform vec3 rim_bottom : source_color = vec3(0.2, 0.04, 0.7);
// Where the moving shine is, in metres across the screen.
uniform float shine = -99.0;

varying vec2 place;

void vertex() {
	place = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xy;
}

void fragment() {
	// Model files count this from the top.
	float height = clamp(1.0 - UV.y, 0.0, 1.0);
	float edge_light = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	if (UV.x < 0.25) {
		vec3 paint = mix(face_bottom, face_top, smoothstep(0.02, 0.85, height));
		// The curved light patch that makes plastic look wet.
		float gloss = smoothstep(0.0, 0.02, height - 0.6 - 0.035 * sin(place.x * 2.2));
		paint = mix(paint, paint * 1.12 + 0.13, gloss * smoothstep(1.35, 0.6, height));
		float band = smoothstep(0.24, 0.0, abs(place.x + place.y * 0.45 - shine));
		// Kept below full brightness, because bright light bleaches the colour out.
		ALBEDO = paint * 0.62;
		EMISSION = paint * 0.12 + vec3(1.0, 0.95, 0.85) * band * 0.75;
		ROUGHNESS = 0.24;
		SPECULAR = 0.6;
	} else if (UV.x < 0.75) {
		ALBEDO = line;
		ROUGHNESS = 0.5;
	} else {
		vec3 paint = mix(rim_bottom, rim_top, height);
		ALBEDO = paint * 0.8;
		EMISSION = paint * (0.1 + edge_light * 0.4);
		ROUGHNESS = 0.28;
		SPECULAR = 0.6;
	}
}
