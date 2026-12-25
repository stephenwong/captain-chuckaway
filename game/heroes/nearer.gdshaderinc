// Shown as if it were this many metres closer, so that nothing hides it on its ride up the beam.
uniform float nearer = 0.0;

void vertex() {
	vec3 seen_at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 seen = PROJECTION_MATRIX * vec4(seen_at, 1.0);
	vec4 judged = PROJECTION_MATRIX * vec4(seen_at - normalize(seen_at) * nearer, 1.0);
	POSITION = vec4(seen.xy, judged.z / judged.w * seen.w, seen.w);
}
