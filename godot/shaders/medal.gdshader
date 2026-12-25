// Un personnage dans un médaillon : fond de sa couleur, bord net, et le buste coupé en rond.
shader_type canvas_item;
render_mode blend_premul_alpha;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 ink : source_color = vec4(0.26, 0.2, 0.2, 1.0);
varying float fade;

void vertex() {
	fade = COLOR.a;
}

void fragment() {
	vec4 seen = texture(TEXTURE, UV);
	float rim = length(UV - 0.5);
	float soft = fwidth(rim);
	vec3 back = mix(tint.rgb, vec3(1.0), 0.45 - 0.35 * UV.y);
	vec3 made = seen.rgb + back * (1.0 - seen.a);
	made = mix(made, vec3(1.0, 0.957, 0.847), smoothstep(0.425 - soft, 0.425, rim));
	made = mix(made, ink.rgb, smoothstep(0.462 - soft, 0.462, rim));
	COLOR = vec4(made, 1.0) * (1.0 - smoothstep(0.497 - soft, 0.497, rim)) * fade;
}
