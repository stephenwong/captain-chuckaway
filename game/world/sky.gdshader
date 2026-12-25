shader_type sky;
// A painted nebula. It never moves, so the reflections on the toys are worked out only once.
uniform sampler3D clouds : repeat_enable, filter_linear;
uniform vec3 deep : source_color;
uniform vec3 middle : source_color;
uniform vec3 high : source_color;
uniform vec3 accent : source_color;
uniform vec3 lamp_colour : source_color;
uniform vec3 back_colour : source_color;
uniform vec3 shift;
uniform float storm = 0.0;

// What the glossy toys reflect: a photo studio with soft lamps, tinted to match the sky.
vec3 studio(vec3 dir) {
	vec3 colour = mix(middle * 0.5, high * 0.55 + vec3(0.16, 0.17, 0.24), smoothstep(-0.5, 0.9, dir.y));
	colour = mix(colour, deep, smoothstep(0.0, -0.9, dir.y) * 0.6);
	float top = smoothstep(0.62, 0.86, dot(dir, normalize(vec3(0.15, 0.9, 0.35))));
	colour += lamp_colour * top * 1.35;
	// Tall soft strips all round, so there is a clean highlight from every side.
	float around = atan(dir.x, dir.z);
	float strip = smoothstep(0.72, 0.95, cos(around * 3.0 + 0.6)) * smoothstep(0.75, 0.3, abs(dir.y - 0.12));
	colour += mix(back_colour, vec3(0.8, 0.86, 1.0), 0.45) * strip * 0.75;
	return colour;
}

vec3 nebula(vec3 dir) {
	vec3 at = dir * 0.5 + shift;
	float broad = texture(clouds, at).r;
	float drift = texture(clouds, at * 1.9 + vec3(broad * 0.7, 0.0, broad * 0.45)).r;
	float wisps = texture(clouds, at * 4.3 + vec3(drift * 0.6, broad * 0.4, 0.0)).r;
	float fine = texture(clouds, at * 10.0 + vec3(0.0, wisps * 0.4, drift * 0.4)).r;
	// Most of the gas gathers in one slanted band, like the Milky Way.
	float band = exp(-pow(dot(dir, normalize(vec3(0.45, 0.83, -0.32))) + 0.30, 2.0) * 3.4);
	float body = broad * 0.50 + drift * 0.34 + wisps * 0.12 + fine * 0.04;
	float gas = smoothstep(0.30 - band * 0.08, 0.86 - band * 0.08, body);
	float glow = smoothstep(0.40 - band * 0.06, 0.92 - band * 0.10, drift * 0.55 + wisps * 0.33 + fine * 0.12) * gas;
	float heart = pow(glow, 1.6);
	float lane = smoothstep(0.50, 0.70, wisps * 0.6 + broad * 0.4) * (1.0 - heart);
	vec3 colour = mix(deep * 0.8, deep * 1.5 + middle * 0.10, smoothstep(-0.8, 0.6, dir.y));
	colour = mix(colour, middle, gas * 0.9);
	colour = mix(colour, high, glow * 0.85);
	colour = mix(colour, accent, heart * (0.5 + 0.35 * storm));
	return colour * (1.0 - 0.38 * lane * gas);
}

void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = studio(EYEDIR);
	} else {
		vec3 colour = nebula(EYEDIR);
		// Darker behind the hold and at the edges of the screen, so the pile stands out.
		vec2 off = SCREEN_UV - vec2(0.5, 0.52);
		float behind = exp(-dot(off * vec2(1.7, 2.3), off * vec2(1.7, 2.3)) * 2.6);
		colour *= mix(1.0, 0.55, behind);
		// A little grain hides the steps between dark colours.
		float grain = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453)
			+ fract(sin(dot(FRAGCOORD.xy, vec2(39.346, 11.135))) * 24634.6345) - 1.0;
		COLOR = max(colour + grain * 0.0022, vec3(0.0));
	}
}
