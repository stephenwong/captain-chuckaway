// Cloudy patterns worked out on the spot, so no pictures have to be loaded.
float speckle(vec3 cell) {
	uvec3 q = uvec3(ivec3(cell)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	return float((q.x ^ q.y ^ q.z) * 1597334673u) / 4294967295.0;
}

float cloud(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = p - cell;
	f = f * f * (3.0 - 2.0 * f);
	vec2 o = vec2(0.0, 1.0);
	return mix(
		mix(mix(speckle(cell), speckle(cell + o.yxx), f.x),
			mix(speckle(cell + o.xyx), speckle(cell + o.yyx), f.x), f.y),
		mix(mix(speckle(cell + o.xxy), speckle(cell + o.yxy), f.x),
			mix(speckle(cell + o.xyy), speckle(cell + o.yyy), f.x), f.y), f.z);
}

// The slow turn of the core's cage, shared by the real cage and its see-through copy.
mat3 cage_turn(float time) {
	vec3 a = normalize(vec3(0.35, 0.9, 0.25));
	float s = sin(time * 0.55);
	float c = cos(time * 0.55);
	float k = 1.0 - c;
	return mat3(
		vec3(k * a.x * a.x + c, k * a.x * a.y + a.z * s, k * a.x * a.z - a.y * s),
		vec3(k * a.x * a.y - a.z * s, k * a.y * a.y + c, k * a.y * a.z + a.x * s),
		vec3(k * a.x * a.z + a.y * s, k * a.y * a.z - a.x * s, k * a.z * a.z + c));
}

// Swirling energy on a ball. x is the bright threads, y is the slow glow under them.
vec2 plasma(vec3 p, float time) {
	vec3 q = p * 2.0 + vec3(0.0, time * 0.25, 40.0);
	vec3 bend = vec3(cloud(q), cloud(q + 17.3), cloud(q + 31.7)) - 0.5;
	float slow = cloud(p * 2.6 + bend * 3.6 + vec3(time * 0.5, 20.0, 9.0));
	float fine = cloud(p * 5.5 + bend * 6.0 + vec3(30.0, -time * 0.9, 50.0));
	float threads = pow(1.0 - abs(2.0 * slow - 1.0), 5.0) + 0.55 * pow(1.0 - abs(2.0 * fine - 1.0), 4.0);
	return vec2(threads, slow);
}
