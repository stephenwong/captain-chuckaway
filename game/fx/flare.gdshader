shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_test_disabled, shadows_disabled, fog_disabled;
// The light of a blast, on one card facing the camera: a glow that gathers, a hot flash, and rings.

uniform float age = 0.0;
/** When the blast lets go. Before this the light only gathers. */
uniform float release = 0.16;
/** Half the width of the card, in metres. */
uniform float reach = 3.0;
uniform float heat = 1.0;
uniform float rings = 1.0;
uniform float ring_time = 0.5;
uniform float seed = 0.0;
/** How bright the light grows while it gathers. */
uniform float gathering = 0.8;
uniform vec3 tint : source_color = vec3(1.0);

void vertex() {
	vec4 middle = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy * reach * 2.0 * length(MODEL_MATRIX[0].xyz), 0.0, 0.0));
}

float ring(float r, float t) {
	float part = t / ring_time;
	if (part <= 0.0 || part >= 1.0) {
		return 0.0;
	}
	float edge = 0.95 * (1.0 - pow(1.0 - part, 3.0));
	float thick = mix(0.034, 0.012, part) * (min(reach, 4.0) + 1.2) / reach;
	float line = exp(-pow((r - edge) / thick, 2.0));
	float wake = smoothstep(edge * 0.35, edge, r) * step(r, edge) * 0.05;
	return (line + wake) * pow(1.0 - part, 1.3);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float t = age - release;
	float gathered = smoothstep(-0.16, 0.0, t) * step(t, 0.0);
	float light = gathered * exp(-r * reach * 2.2) * gathering;
	float after = max(t, 0.0);
	float flash = step(0.0, t) * exp(-after * 13.0) * heat;
	float spikes = pow(abs(cos(angle * 3.0 + seed)), 26.0) + 0.6 * pow(abs(cos(angle * 5.0 + seed * 2.3)), 40.0);
	float metres = r * reach;
	light += flash * (exp(-metres * metres * 3.2) * 2.6 + exp(-metres * 1.25) * 0.75 + spikes * exp(-r * 4.4) * 0.7);
	float waves = ring(r, t) + step(1.5, rings) * ring(r, t - 0.07) * 0.8 + step(2.5, rings) * ring(r, t - 0.14) * 0.6;
	vec3 colour = mix(tint, vec3(1.0), clamp(light * 0.8 - 0.25, 0.0, 0.92)) * light * 1.9;
	colour += mix(tint, vec3(1.0), 0.22) * waves * 2.2 * min(heat, 1.3);
	// Eases off towards white, so that the flash has a soft edge and not a hard disc.
	colour /= 1.0 + 0.2 * max(colour.r, max(colour.g, colour.b));
	ALBEDO = colour * smoothstep(1.0, 0.86, r);
}
