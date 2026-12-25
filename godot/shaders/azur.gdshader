// Le ciel de la plage que Mamie imagine : des bandes de bleu tramées, un gros soleil et ses rayons qui tournent.
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec2 side = vec2(90.0, 40.0);
uniform vec2 sun = vec2(-9.4, 3.6);
uniform float motion = 1.0;

void fragment() {
	vec2 p = floor((UV - 0.5) * vec2(side.x, -side.y) * 7.0) / 7.0;
	float high = clamp((p.y + 4.0) / 15.0, 0.0, 1.0) * 5.0;
	float mesh = mod(floor(p.x * 7.0) + floor(p.y * 7.0), 2.0);
	float band = floor(high + (fract(high) > 0.84 ? mesh : 0.0));
	vec3 col = mix(vec3(0.80, 0.955, 0.950), vec3(0.345, 0.735, 0.900), clamp(band / 4.0, 0.0, 1.0));
	vec2 q = p - sun;
	float r = length(q);
	float ray = sin(atan(q.y, q.x) * 12.0 + TIME * 0.18 * motion);
	col = (r > 3.1 && r < 5.0 + 0.9 * sin(atan(q.y, q.x) * 6.0 + 1.0) && ray > 0.35) ? mix(col, vec3(1.0, 0.95, 0.70), 0.75) : col;
	col = r < 2.65 ? vec3(1.0, 0.95, 0.68) : col;
	col = r < 2.25 ? vec3(1.0, 0.855, 0.42) : col;
	ALBEDO = pow(col, vec3(2.2));
}
