// Une image dans un nuage de pensée : bord en boules qui respirent, liseré de papier, trait d'encre.
shader_type canvas_item;
uniform float aspect = 1.9;
uniform vec4 ink : source_color = vec4(0.26, 0.2, 0.2, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float d = (length(p / vec2(aspect * 0.43, 0.41)) - 1.0) * 0.41;
	for (int i = 0; i < 15; i++) {
		float a = TAU * float(i) / 15.0;
		vec2 c = vec2(cos(a) * aspect * 0.385, sin(a) * 0.335);
		d = min(d, length(p - c) - 0.115 - 0.022 * sin(float(i) * 2.4) - 0.006 * sin(TIME * 1.6 + float(i) * 1.7));
	}
	float soft = fwidth(d);
	vec3 seen = texture(TEXTURE, UV).rgb;
	seen = mix(seen, vec3(1.0, 0.975, 0.91), smoothstep(-0.034 - soft, -0.034, d));
	seen = mix(seen, ink.rgb, smoothstep(-0.012 - soft, -0.012, d));
	COLOR = vec4(seen, COLOR.a * (1.0 - smoothstep(-soft, 0.0, d)));
}
