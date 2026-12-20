global uniform vec4 day_tint;
// Sérigraphie à trois encres pour l'eau du monde.
uniform vec3 water_col : source_color = vec3(0.026, 0.42, 0.53);
uniform vec3 water2_col : source_color = vec3(0.032, 0.60, 0.64);
uniform vec3 foam_col : source_color = vec3(0.50, 0.90, 0.81);
uniform float speed = 0.65;

vec3 water(vec2 p, float t) {
	p.y *= 1.65;
	p += 0.1 * vec2(sin(p.y * 1.7 + t), cos(p.x * 2.0 - t));
	float wave = sin(2.0*p.y + t + cos(p.x + t*0.42)) + 0.48 * cos(p.y*3.0 - p.x*1.6 + t);
	float glint = sin(p.y*5.0 + t*1.8 + sin(p.x*3.0)) + cos(p.x*3.7 - t);
	vec3 col = mix(water_col, water2_col, 0.32 + 0.44 * smoothstep(0.0,0.07,wave));
	col = mix(col, water2_col, smoothstep(1.0,1.05,wave));
	col = mix(col, foam_col, smoothstep(1.83,1.88,glint));
	return col;
}
