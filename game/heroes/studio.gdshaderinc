// A small studio of lamps for shiny things to mirror, so that they gleam in any scene.
vec3 studio(vec3 way) {
	float up = way.y;
	vec3 room = mix(vec3(0.16, 0.07, 0.05), vec3(0.5, 0.42, 0.34), smoothstep(-0.9, 0.1, up));
	room = mix(room, vec3(0.95, 0.9, 0.86), smoothstep(-0.05, 0.75, up));
	// A dark horizon is what makes metal look like metal.
	room *= 1.0 - 0.72 * exp(-pow((up + 0.06) * 6.0, 2.0));
	float turn = atan(way.x, way.z);
	float lamp = smoothstep(0.35, 0.2, abs(turn - 0.7)) * smoothstep(0.12, 0.3, up) * smoothstep(0.85, 0.7, up);
	lamp += 0.7 * smoothstep(0.22, 0.12, abs(turn + 1.5)) * smoothstep(-0.1, 0.1, up) * smoothstep(0.75, 0.6, up);
	return room + vec3(2.6) * lamp;
}
