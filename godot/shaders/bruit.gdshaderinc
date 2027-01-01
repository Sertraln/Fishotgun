// Du bruit doux, en deux et trois dimensions, pour les effets des objets (flammes, lave, souffle).
float bruit_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float bruit(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(bruit_hash(i), bruit_hash(i + vec3(1, 0, 0)), f.x), mix(bruit_hash(i + vec3(0, 1, 0)), bruit_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(bruit_hash(i + vec3(0, 0, 1)), bruit_hash(i + vec3(1, 0, 1)), f.x), mix(bruit_hash(i + vec3(0, 1, 1)), bruit_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
