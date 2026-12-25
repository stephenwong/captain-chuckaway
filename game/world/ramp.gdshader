shader_type spatial;
// The floor plates that slope down to the hatch. Arrows of light run along them towards it.
// UV is in metres: across from the middle of the plate, and up the slope from the hatch.
uniform vec3 metal : source_color = vec3(0.19, 0.22, 0.40);
uniform vec3 light : source_color = vec3(0.31, 0.96, 0.90);
uniform float flow = 0.0;
uniform float near = 0.0;
varying float tall;

void vertex() {
	tall = VERTEX.y;
}

void fragment() {
	float up = UV.y;
	float across = abs(UV.x);
	// The plate gets wider up the slope, so its slanted edges run through the corners.
	float to_corner = (0.85 + up * 0.854 - across) * 0.76;
	float seam = 1.0 - smoothstep(0.015, 0.03, min(to_corner, min(abs(across - 0.62), abs(up - 0.78))));
	float ridge = smoothstep(0.03, 0.045, min(to_corner, min(abs(across - 0.62), abs(up - 0.78))))
		- smoothstep(0.045, 0.075, min(to_corner, min(abs(across - 0.62), abs(up - 0.78))));
	float arrow_at = up + across * 0.55;
	float stripe = fract(arrow_at * 3.0 + flow * 0.55);
	float arrow = smoothstep(0.30, 0.36, stripe) * (1.0 - smoothstep(0.56, 0.62, stripe));
	arrow *= 1.0 - smoothstep(0.26, 0.30, across);
	arrow *= smoothstep(0.08, 0.2, up) * (1.0 - smoothstep(0.65, 1.2, up));
	float spill = exp(-up * 3.2);
	ALBEDO = metal * (1.0 - 0.62 * seam) * (1.0 + 0.5 * ridge) * mix(0.8, 1.15, tall / 0.7);
	EMISSION = light * (arrow * (0.34 + 0.6 * near) + spill * (0.16 + 0.3 * near));
	ROUGHNESS = 0.45;
}
