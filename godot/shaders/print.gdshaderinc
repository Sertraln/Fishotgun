// Deux ombres froides, papier chaud et trame dans la pénombre.
void light() {
	float diffuse = dot(NORMAL, LIGHT);
	float band = smoothstep(0.15, 0.19, diffuse) * smoothstep(0.39, 0.47, ATTENUATION);
	float rim = smoothstep(0.72, 0.76, diffuse) * band;
	vec2 uv = FRAGCOORD.xy * 0.205;
	vec2 dot_uv = fract(vec2(uv.x + uv.y, uv.x - uv.y) * 0.71) - 0.5;
	float halftone = 1.0 - smoothstep(0.14, 0.27, length(dot_uv));
	vec3 shade = vec3(0.50, 0.59, 0.72) * (1.0 - 0.15 * halftone);
	vec3 sun = vec3(0.95, 0.89, 0.76) + rim * vec3(0.09, 0.08, 0.08);
	DIFFUSE_LIGHT += ALBEDO * mix(shade, sun, band) * LIGHT_COLOR / PI;
}
