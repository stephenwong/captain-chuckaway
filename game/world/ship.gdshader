shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// The roof of the salvage ship below. It melts into the dark towards its edge.
uniform vec3 dark : source_color = vec3(0.045, 0.055, 0.13);
uniform vec3 pale : source_color = vec3(0.13, 0.16, 0.33);
uniform vec3 light : source_color = vec3(0.30, 0.86, 1.0);
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.42);
uniform float flow = 0.0;
uniform float near = 0.0;
varying vec2 at;

float line(float value, float width) {
	return 1.0 - smoothstep(width * 0.5, width, abs(value));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float far = length(at);
	float around = atan(at.y, at.x);
	float plate = floor(around / 6.2831 * 12.0 + 0.5);
	float spoke = abs(fract(around / 6.2831 * 12.0) - 0.5) * 6.2831 / 12.0 * far;
	float seams = max(line(far - 3.0, 0.05), line(far - 4.3, 0.06)) + line(spoke, 0.05) * step(2.1, far);
	vec3 colour = mix(pale, dark, smoothstep(1.6, 5.4, far));
	colour *= 0.86 + 0.14 * sin(plate * 4.7 + floor(far * 0.77) * 2.9);
	colour *= 1.0 - 0.55 * clamp(seams, 0.0, 1.0);
	// The landing ring, which lights up as the core comes near.
	float ring = line(far - 1.75, 0.07);
	float spill = exp(-abs(far - 1.75) * 2.6);
	colour += light * (ring * (0.7 + 0.8 * near) + spill * (0.14 + 0.18 * near));
	// Rings of light close in on the middle of the landing hole, like a target.
	float target = smoothstep(0.7, 0.98, fract(far * 1.7 + flow * 0.35)) * smoothstep(0.1, 0.5, far);
	colour = mix(colour, light * (0.04 + 0.16 * target), 1.0 - smoothstep(1.45, 1.66, far));
	// Marks at the four corners show how to line up.
	float quarter = abs(abs(fract(around / 6.2831 * 4.0) - 0.5) - 0.5) * 6.2831 / 4.0 * far;
	colour += light * 0.55 * line(quarter, 0.09) * step(1.95, far) * step(far, 2.28);
	// Small guide lamps take turns to blink.
	float slot = around / 6.2831 * 24.0;
	vec2 spot = vec2((fract(slot) - 0.5) * 6.2831 / 24.0 * far, far - 2.45);
	float blink = 0.35 + 0.65 * smoothstep(0.5, 1.0, sin(floor(slot) * 0.785 - flow * 2.0) * 0.5 + 0.5);
	colour += lamp * exp(-dot(spot, spot) * 340.0) * blink * 1.1;
	// A little grain hides the steps between dark colours.
	float grain = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	ALBEDO = max(colour + grain * 0.004, vec3(0.0));
	ALPHA = 1.0 - smoothstep(3.2, 6.2, far);
}
